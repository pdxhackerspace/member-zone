# Membership State Machine

A member's standing is one value: `users.membership_state`. Everything else about their
access — whether the door opens, what the member list shows, whether a reminder goes out —
is derived from it.

This document is the specification. If the code and this document disagree, one of them is
a bug.

---

## Where the logic lives

All of it is on `User`, split across five concerns so no single file outgrows RuboCop's
class-length limit:

| File | Responsibility |
| --- | --- |
| `app/models/concerns/membership_state.rb` | The enum, the `TRANSITIONS` table, the guard that enforces it, and the scopes |
| `app/models/concerns/membership_transitions.rb` | The transition methods (`approve_application!`, `ban!`, …) and the guard |
| `app/models/concerns/membership_payments.rb` | Every rule about payments and cancellations: what revives a member, what a cancellation notice does, what counts as coming back |
| `app/models/concerns/membership_state_resolution.rb` | Deadlines: what a state becomes when its clock runs out |
| `app/models/concerns/membership_state_projection.rb` | Rewriting the cached columns (`active`, `membership_status`, `dues_status`) |

`Membership::ActiveStatus` still exists as a thin adapter for older callers. It delegates;
it decides nothing.

Nothing outside `User` computes membership state. Controllers, jobs, rake tasks, and
webhook handlers call a transition method that names what happened. The UI reads state and
displays it.

---

## The states

| State | Access | Ends when |
| --- | --- | --- |
| `unknown` | No | An admin reconciles the import against a real membership |
| `new_member` | **Yes** | Building access training is granted, or `new_member_expiry_days` passes |
| `provisional_member` | **Yes** | They pay, or `new_member_grace_period_days` passes |
| `current_member` | **Yes** | `dues_paid_through_at` plus `payment_grace_period_days` passes |
| `overdue_member` | **Yes** | They pay, or `overdue_grace_period_days` passes |
| `cancelled_member` | **Yes** | `dues_paid_through_at` passes |
| `inactive_member` | No | A payment lands |
| `guest_member` | **Yes** | `dues_due_at` passes, if one was set |
| `sponsored_member` | **Yes** | An admin removes the sponsorship |
| `banned_member` | No | An admin lifts the ban |
| `deceased_member` | No | Never — terminal |

`new_member` and `provisional_member` are both pre-payment states. The difference is that
a new member has not yet been trained on building access, so nothing is counting down
except the long expiry cap; a provisional member has been trained and is inside the short
grace window before their first payment is expected.

`unknown` is narrower than it sounds. It is the bootstrap value for a record nothing has
happened to yet, and where an unreconciled legacy import sits. It is *not* where a member
with no payment history goes — that member is inactive, which is the same conclusion
`state_from_payment_history` reaches when a ban or a sponsorship is lifted. A member
showing as undetermined who plainly just never paid is a data bug, not a state.

Members turn up in ways that say nothing about whether they pay: a Slack account, a name
on an unmatched badge scan, the first screen of the onboarding wizard. Those records start
at `User.initial_membership_state`, which reads the **Inactive synced as active** switch on
the member list. That switch is the admin saying whether MemberZone's ignorance should cost
somebody their access, so with it on a discovered member gets the onboarding window and with
it off they are created inactive. Either way a linked payment overrides it immediately.

There is deliberately no `applicant` state. A membership application is a
`MembershipApplication`, not a member, and it only becomes a `User` when an Executive
Director approves it — at which point `FinalizeApproval` creates the record and
`approve_application!` moves it straight to `new_member`. A rejected application never
produces a user at all.

`legacy` and `emergency_active_override` remain orthogonal boolean columns, not states.
`is_sponsored` mirrors `sponsored_member`: every save sets it from the state, the same way
`payment_type` is dictated for a sponsored member. Service accounts bypass the machine
entirely: their `active` flag is whatever an admin set, and nothing projects over it.

```mermaid
stateDiagram-v2
    [*] --> new_member: application approved
    new_member --> provisional_member: building access training
    new_member --> current_member: payment
    new_member --> inactive_member: expiry cap
    provisional_member --> current_member: payment
    provisional_member --> overdue_member: grace expired
    current_member --> current_member: payment
    current_member --> overdue_member: payment grace expired
    overdue_member --> current_member: payment
    overdue_member --> inactive_member: overdue grace expired
    current_member --> cancelled_member: cancellation received
    overdue_member --> cancelled_member: cancellation received
    cancelled_member --> inactive_member: paid-through date passed
    cancelled_member --> current_member: payment
    inactive_member --> current_member: payment
    current_member --> banned_member: admin ban
    banned_member --> current_member: unban, payments current
    banned_member --> inactive_member: unban, payments lapsed
    current_member --> deceased_member: admin marks deceased
    deceased_member --> [*]
```

---

## Transitions

Each method names an event and returns `false` when the move does not apply — either
because the member is already there, or because `TRANSITIONS` forbids it. Callers should
check the result; a refused move is an ordinary answer, not an exception.

| Method | Event | Result |
| --- | --- | --- |
| `approve_application!` | An application is approved | `new_member` |
| `grant_building_access!` | Building access training recorded | `provisional_member` |
| `record_payment!(paid_at:, **attrs)` | A payment is recorded | `current_member` when `payment_revives?`; otherwise only the bookkeeping is saved |
| `record_subscription_return!(started_at)` | A subscription starts or resumes | `current_member` for a cancelled member still covered who resubscribed after cancelling |
| `settle_cancellation!(cancelled_at)` | A cancellation notice arrives | `cancelled_member`, played forward to `inactive_member` if the paid-through date has passed |
| `ban!` | Admin bans | `banned_member` |
| `unban!` | Admin lifts a ban | Recomputed from payment history |
| `mark_deceased!` | Admin marks deceased | `deceased_member`, `payment_type: inactive` |
| `mark_sponsored!` | Admin sponsors | `sponsored_member`. Clears a leftover payment date; keeps a deliberate access end |
| `unmark_sponsored!` | Sponsorship ends | Due date recalculated from payments, then standing from that date |
| `mark_guest!(duration_months:)` | Admin grants guest access | `guest_member` |
| `expire_membership_state!` | A deadline passed | Whatever the deadline leads to |

`unban!` and `unmark_sponsored!` both fall back to `state_from_payment_history`: current if
the member's payments still cover them, inactive otherwise. Never `unknown` — we know what
happened to them, and a member with nothing paying for them is inactive.

`unmark_sponsored!` recalculates `dues_due_at` from payments before that check. The date
left on a sponsored member is either blank or an access end, and a payment made while they
were sponsored does not move it. Reading the old bill would mark them inactive on the day
the sponsorship ended, including when a later payment still covers them.

`mark_sponsored!` clears a payment date left over from before the sponsorship. It keeps an
end that was chosen on purpose: the access end a guest already had, a duration submitted
with the sponsorship (`sponsored_guest_duration_months`), or `access_until:` passed in.

## What a payment means

Only a real payment makes someone current: a PayPal, Recharge, or Ko-fi charge, or a cash
payment. There is no admin action that marks a member paid without one. "Mark Dues
Received" on the manual payments page records a cash payment for the plan's price, the
onboarding wizard records the cash collected at signup, and a paying member onboarded with
no payment yet starts as `new_member`. The Reports page has no "Paying" bulk action.

`payment_revives?(paid_at, first_seen:)` in `MembershipPayments` is the whole test, and
every path asks it — the syncs, cash payments, the cleanup and link rake tasks:

- `banned_member`, `deceased_member`, and `sponsored_member` (`PAYMENT_LOCKED_STATES`) are
  never moved by a payment. The payment is still recorded.
- The payment has to come after the most recent cancellation, from the stamp or the ledger.
  A timed charge has to be later than the notice, so the renewal a member cancels straight
  after does not undo the cancellation. A cash payment carries only a date, so one dated on
  the cancellation day or later counts.
- A payment the caller has never applied before (`first_seen: true` — a new charge, a newly
  linked one, a new cash payment) is news. So is any payment after a recorded cancellation:
  a return clears the stamp, so nothing since it has been acted on.
- Anything else — a sync or cleanup re-reading a stored charge, an edit to an old cash
  payment — counts only if it is dated on or after `membership_state_entered_at`. The entry
  day counts: overdue entry is stamped at the dues date, and the renewal usually carries
  that date.

`apply_payment_updates` also requires the payment to be inside the plan's billing window
before it sets `current_member`; `record_payment!` leaves coverage to the expiry resolution
on save, which moves a member whose payment no longer covers them straight on.

A cancelled member who resubscribes is back as soon as the subscription starts, while their
last payment still covers them (`record_subscription_return!`). One who has already gone
inactive comes back with the first charge on the new subscription; the subscription start
is filed in the ledger either way, so the mail guards know they returned. A new subscription
is dated from when it was created. Reactivating the one that was cancelled keeps that
original start, so the nightly sync dates the return from when Recharge last updated it,
which is the activation a missed webhook would have reported.

`Recharge::PaymentSynchronizer` still refreshes `recharge_most_recent_payment_date` and the
customer id for every member with a charge, and applies only the newest charge created or
newly linked in that run. PayPal's synchronizer applies a payment when the row is first
linked.

`sponsored_member → current_member` stays in `TRANSITIONS` because `unmark_sponsored!` lands
there when their payments still cover them. The admin edit form refuses a state change into
or out of `sponsored_member` and points at the Sponsor action, which is what keeps the flag
and the state from splitting.

`Recharge::SubscriptionCancellation` files the payment event either way, then returns
`:already_processed` when `membership_cancelled_at` is present and at least as new as the
subscription's `cancelled_at`, and `:superseded` when `returned_after?(cancelled_at)` — a
later payment or a new subscription — so a stale CANCELLED row cannot undo someone who came
back. Otherwise it hands the notice to `settle_cancellation!`.

### Illegal transitions are refused, not raised

`TRANSITIONS` lists the legal moves out of each state, and `deceased_member` has no exits at
all. The rule is enforced in two places against the same predicate, `can_transition_to?`:

- **Transition methods** check it before assigning, in `transition_to!`, and return `false`.
  Callers ask for impossible moves routinely — a bulk action on a report row, a Recharge
  cancellation for someone we buried — so `ban!` on a deceased member is a question with the
  answer "no", not a 500.
- **Validation** catches everything else. A stray `update!(membership_state: …)` adds a
  validation error rather than saving, so nothing can silently corrupt someone's standing.

Two callers legitimately need to place a member anywhere: the admin edit form and data
backfills. Both set `allow_any_membership_state_transition = true` on the record first,
which lifts both checks.

Because a refusal is silent, anything with a UI has to look at the return value.
`UsersController` and `ReportsController` both flash the failure instead of reporting
success over a no-op.

---

## Deadlines

Three of the timed states run off `membership_state_entered_at`, stamped automatically
whenever the state changes. The rest run off `dues_paid_through_at`.

| State | Deadline |
| --- | --- |
| `new_member` | entered_at + `new_member_expiry_days` (default 90) |
| `provisional_member` | entered_at + `new_member_grace_period_days` (default 14) |
| `overdue_member` | entered_at + `overdue_grace_period_days` (default 30) — entered_at is the dues date, see below |
| `current_member` | `dues_grace_ends_at` — `dues_paid_through_at` + `payment_grace_period_days` (default 5) |
| `cancelled_member`, `guest_member` | `dues_paid_through_at` |

`dues_paid_through_at` prefers `dues_due_at` when it is set. Members with no membership
plan never got one, so it falls back to their last payment plus the plan's billing window
(32 days by default). Nil means nothing is counting down: a one-time plan, or no payment
history to measure from.

### How `dues_due_at` is chosen

`Membership::PaymentCoverage` is the only calculation. A payment, a deleted or edited cash
payment, the end of a sponsorship, `membership:cleanup`, and `payments:link` all use it.

Every payment contributes an end date. PayPal, Recharge, and Ko-fi are measured on the
member's plan. A cash payment is measured on the plan stored on that payment, which can be
a longer personal plan than the one on the member. The due date is the latest of those
ends. A smaller or backdated payment does not pull it earlier — time already paid for stays
paid for. Deleting or editing a payment is the exception: the date is rebuilt from what
remains, and it can move earlier when the payment that covered the extra time is gone.

Sponsored and guest members are left out of that. Their date is an access end, not a bill,
and a payment does not move it. The membership card says "Next payment" for a paying
member, and "overdue" only then. A sponsored or guest member sees "Access through…" when an
end date is set, and no date when it isn't. A cash member sees the plan their payment used.

`membership:cleanup` counts cash. Without that, a member who only paid cash looked like
they had never paid, and the task marked them inactive. Guests are skipped entirely — a
payment on file is not a bill for them. `payments:link` counts
cash when it resets dates, and it will not move a due date earlier. The cleanup preview
measures a plan it would match, even though the dry run has not saved that plan yet.

```bash
rake membership:preview_dues   # dry run — dates that would change, and sponsored past dates
rake membership:repair_dues    # correct dates and restore members who are still paid up
```

The repair writes the coverage date even when that is sooner than the stored one, and
restores `inactive_member` and `overdue_member` whose corrected date still covers them.
State-entry email is suppressed for the run. It skips banned, deceased, cancelled, and
guest members — a guest's date is an access window someone set. A member whose
cancellation is still on file can get a corrected date, but repair will not bring them
back to current while that notice stands. Sponsored members with a date already in the
past are listed and not changed. Run
the preview first.

### Why a current member gets a grace period and nobody else does

The dues date is when we expect the money, not when we can see it. A card is retried, a
bank transfer settles overnight, and either way the payment only reaches MemberZone when
the next Recharge or PayPal sync runs — which is *after* `Membership::TickJob`, by design,
so the syncs see today's states. Ending `current_member` on the dues date itself therefore
files a member as late for a payment nobody could have observed yet, and starts the
overdue reminder sequence counting from it.

`dues_grace_ends_at` is that wait, and `payment_grace_period_days` is how long it lasts. It
applies to `current_member` alone. A cancelled member's paid-through date is the end of
what they bought and a guest's is the end of a window somebody granted them; no payment is
on its way in either case, so there is nothing to wait for. `state_from_payment_history`
reads the same deadline, so lifting a ban on someone's dues date does not file them as
lapsed on the spot either.

### Every offset counts from the dues date

The three things that happen to a member who stops paying — they stop being current, they
start hearing about it, they lose access — are three separate decisions, and each one is an
offset from the dues date rather than from the stage before it:

| Day, on the defaults | What happens | Setting |
| --- | --- | --- |
| 0 | Dues fall due. Still `current_member` | — |
| 5 | `current_member` → `overdue_member` | `payment_grace_period_days` |
| 5 | First `payment_past_due` email | the reminder's `start_offset_days` |
| 30 | `overdue_member` → `inactive_member`, `membership_lapsed` email | `overdue_grace_period_days` |

Nothing here stacks. Turning the payment grace up to 10 delays only the move to
`overdue_member`; the reminders still start on day 5 and the member still lapses on day 30.
That is what `expiry_entry_anchor` is for: when a member leaves `current_member`, the clock
on `overdue_member` — `membership_state_entered_at` — is stamped at the dues date rather
than at the deadline that fired, which is the one place in resolution where the anchor is
not the deadline. `PaymentOverdueEligibility.overdue_since` reads the same dues date, for
members the tick job has already moved and for those it has not.

Two consequences worth knowing. A payment grace longer than the overdue grace puts a member
in `overdue_member` and `inactive_member` on the same day — the settings page says the two
are counted from the same date, and nothing stops an admin setting them that way. And an
admin who puts a member in `overdue_member` by hand is materializing the clock if they had
a dues date that had passed, so it stays the anchor; a member with nothing paying for them
has no dues date at all, and their overdue grace starts at the move.

Because the anchor is the dues date either way, this changed nothing for members already
sitting in `overdue_member`: their `membership_state_entered_at` was stamped at the dues
date before this existed too, so they lapse on exactly the day they always would have. The
only member the payment grace moves is one still in `current_member`.

### Resolved on read, materialized nightly

`effective_membership_state` applies elapsed deadlines every time it is called, chaining
through up to four hops so a provisional member whose grace ran out months ago resolves
through `overdue_member` to `inactive_member` in a single pass. `before_save` writes the
resolved state back, so any save fixes a stale row.

`User#active?` uses the same resolved state, so building access and Authentik sync stay
correct between runs even when the cached `active` column has drifted. Reports and member
list filters read the column directly; those counts catch up when the job runs.

`Membership::TickJob` runs daily at 4:00 AM, ahead of the payment syncs and reminders so
they see today's states. It materializes expiries into the column and reconciles any
`active` flag that has drifted from what the state implies. The logic lives in
`Membership::StateTick`, which the job, the preview rake task, and `membership:reconcile_active`
(all of which invoke the job) share. It is not what keeps access correct — read-time
resolution does that — but it is what makes the stored state match reality for reminders,
reports, and the member list, and what fires the state-entry email for members who fall
inactive.

---

## The projected columns

`active`, `membership_status`, and `dues_status` are rewritten from `membership_state` on
every save. They exist so queries, reports, and views written before the state machine keep
returning what they always returned.

**Do not assign them.** Anything you write is overwritten on the next save. Move the member
instead, with a transition method.

`membership_status` maps the state onto the old enum. Members behind on dues but still on the
rolls (`overdue_member`) stay `paying` and are distinguished by `dues_status`;
`inactive_member` is `inactive`, whether they cancelled or stopped paying.
`dues_status` maps onto `current` / `lapsed` / `inactive` / `unknown`.

`payment_type` is mostly not a projection — it records a real payment channel we learned from
a payment — but two states settle the question themselves and overwrite it: a sponsored member
pays by `sponsored` and a deceased one by `inactive`. Without that, a sponsored member whose
PayPal history turned up in a sync ended up filed under `paypal`, and one who had never paid
anything sat in the "Payment type unknown" report as though nobody were billing them by
mistake.

Plan-less payment windows also come from `MembershipSetting`: `planless_payment_window_days`
(default 32) and `payment_currency_buffer_days` (default 2, added to a plan's billing cycle).

New code should read `membership_state` and use the scopes:

```ruby
User.access_granting          # states that open the door
User.dues_lapsed              # overdue_member, inactive_member
User.dues_current             # new, provisional, current
User.membership_undetermined  # unknown
User.in_membership_states(%w[overdue_member cancelled_member])
```

---

## Email and reminders

Everything here goes through `QueuedMail`, which holds a message in the outbound review
queue unless its template opts out of review.

| Trigger | Template | Cadence |
| --- | --- | --- |
| Entering `cancelled_member` | `membership_cancelled` | Once, guarded by `membership_cancelled_email_sent_at` |
| `ban!` | `membership_banned` | Once per ban |
| Entering `inactive_member` | `membership_lapsed` | Once per lapse, **unless they cancelled**, and only while the `payment_overdue` reminder is enabled |
| Being in `overdue_member` | `payment_past_due` | The `payment_overdue` reminder cadence (default: 5 days after the dues date, then weekly), while the reminder is enabled |
| Being in `new_member` | `orientation_reminder` | The `orientation` reminder cadence (default: 14 days after approval, then every 14), while the reminder is enabled |
| `mark_deceased!` | — | No email |

The overdue reminder is a `ReminderSetting` keyed `payment_overdue`, **disabled by
default**. `PaymentOverdueReminderJob` runs daily at 7:30 AM and
`Reminders::PaymentOverdueEligibility` decides who is due: members whose resolved state is
still `overdue_member` and whose cadence says a reminder is due (by default the first at 5
days past the moment they fell behind, then every 7), with an email address, no reminder
already waiting in the queue, and not a service account. Reading the resolved state rather
than the column means a member whose overdue grace has run out does not get one last nag on
their way to inactive. Cancelled members are excluded by design — they told us they were
leaving — as are members with a cancellation on file that has not been reconciled yet (see
below).

This reminder has no grace period of its own: waiting before the first reminder *is* the
start offset, configured on the Reminders page like every other reminder's. See
[notifications.md](notifications.md) for the cadence columns.

The offset is measured from `PaymentOverdueEligibility.overdue_since`, which
is `membership_state_entered_at` for a member already sitting in `overdue_member` and
`membership_state_expires_at` — the deadline that has already passed — for one whose stored
state still reads `current_member` or `provisional_member`. Either way it is the day the
member actually fell behind, not the day `Membership::TickJob` noticed, so a late bank
transfer or a retried card has the same window however the state was materialized. It is
also the reminder's anchor, so a member who pays up and falls behind again starts the
sequence over rather than resuming where they left off.

Falling behind means the dues date, not the end of `payment_grace_period_days`. The payment
grace keeps the *state machine* from calling a member late while their money may still be
clearing; it is not a decision about when to start writing to them, which is what the start
offset is. Both are offsets from the dues date, so changing either leaves the other where
it was.

`payment_past_due` and `membership_lapsed` chase two different populations and are often
confused for each other. `payment_past_due` repeats while a member is `overdue_member` and
still has access; `membership_lapsed` fires once on entry to `inactive_member`, which is
where `overdue_grace_period_days` lands them. One member moves through both in sequence, so
the two lists overlap only in the sense that the second is fed by people who have aged out of
the first.

Because that sequence is one story to the member, the `payment_overdue` reminder owns all of
it. `membership_lapsed` is named in the reminder's `email_template_keys`, sits in the
`payment_overdue` notification category rather than `membership_status`, and
`MembershipNotifications#notify_membership_lapsed` returns early unless the reminder is
enabled. One switch silences the whole sequence and one opt-out covers both emails.

Two things still differ, and both are visible on the reminder page. `NotifyPaymentOverdue`
does not send the lapse notice — the state change does, which is why "Send now" only covers
the past-due reminders — and the reminder ships **disabled**, so a deployment that has never
turned it on sends no lapse notices at all.

The orientation reminder is a `ReminderSetting` keyed `orientation`, **disabled by default**.
`OrientationReminderJob` runs daily at 7:45 AM and `Reminders::OrientationEligibility` decides
who is due: members whose resolved state is still `new_member`, with no training recorded
against the building access topic, and whose cadence says a reminder is due — by default
14 days after approval, then every 14. `new_member` already means
"approved, nothing has granted building access yet", so recording the training ends the
reminders by moving the member to `provisional_member`; the training check is a backstop for
members who reached `new_member` already trained, where the transition never fired. Reading
the resolved state keeps the reminder off members whose `new_member_expiry_days` window has
run out — they are on their way to inactive, and booking an orientation is no longer the
point.

Members still waiting on their orientation are also left out of the dues-lapsed report:
somebody who was never let into the building is not a billing problem yet.

That exemption only holds because the awaiting-orientation report is wider than the reminder.
The reminder writes to `new_member` alone (`OrientationEligibility.reminder_scope`), but the
report covers every untrained member in `AWAITING_ORIENTATION_STATES` — `new_member`,
`provisional_member`, `current_member`, `overdue_member`. Paying before booking an orientation
moves a member straight to `current_member`, and from there they can lapse to `overdue_member`
without ever having been let into the building; if the report still listed only `new_member`,
that member would be missing from the dues-lapsed report and the orientation report at once.
Ended and deliberate states — `inactive_member`, `cancelled_member`, `banned_member`,
`guest_member`, `sponsored_member` — stay off it, because nobody is booking an orientation for
a membership that is over.

The wider states apply only when a building access topic is configured. With none set there is
no training record to be missing, both training scopes match everybody, and the state is the
whole test — so the report falls back to `new_member`, the one state that says on its own that
a member has not been in yet. Otherwise the entire paying roster would land on the report and
every overdue member would appear on the dues-lapsed report at the same time.

The cancellation email promises reactivation without reapplying within
`reactivation_grace_period_months` (default 12) and points anyone past that at the support
address.

### A cancellation outlives `cancelled_member`

`cancelled_member` is a waiting room. When the paid-through date passes, the member becomes
`inactive_member` — the same state as someone who quietly stopped paying — and the state
alone can no longer tell the two apart. Left there, the lapse email chases someone who
chose to leave, told us so, and was already told their access ran to a date that has now
arrived.

So the fact is kept separately from the state, on `users.membership_cancelled_at`:

- `settle_cancellation!(cancelled_at)` is how a notice is applied, by the webhook, the
  subscription sync, and the reconciler alike. It stamps it alongside the transition,
  backdates the entry to the cancellation, and plays any passed deadline forward.
- `note_cancellation!(cancelled_at:)` stamps it for a member whose standing has nowhere to
  go — already lapsed, banned, dead. Nothing moves.
- `cancellation_recorded?` asks whether the stamp is set — the question for code deciding
  whether there is bookkeeping left to do.
- `cancellation_on_file?` is the broader question, and the one anything about to mail a
  member asks. It takes the most recent word that they cancelled — the stamp **or** an
  unprocessed `subscription_cancelled` payment event — and is true unless something says they
  came back since. `notify_membership_lapsed` and `PaymentOverdueEligibility` both use it,
  because `Membership::TickJob` walks members from `overdue_member` to `inactive_member`
  without passing through `cancelled_member`, so a filed notice nobody has reconciled yet has
  to be enough on its own.
- `returned_after?(moment)` is what "came back" means, in one place. A payment on the row is
  the obvious evidence; `RETURN_EVENT_TYPES` (`payment`, `subscription_started`,
  `subscription_resumed`) covers the returns the columns never hear about, since Recharge
  opens a fresh subscription rather than reviving the cancelled one.
  `Membership::CancellationReconciler` asks the same method before leaving a member's standing
  alone. The two have to agree: a return the reconciler honours but the mail guards ignore
  leaves the member in a deadlock, with nothing to move their standing and nothing willing to
  chase them again.
- Entering any of `REJOINED_STATES` — `new_member`, `provisional_member`, `current_member` —
  clears it, along with `membership_cancelled_email_sent_at`. A member who came back is not a
  member who left, so a later lapse reads as a lapse and a second cancellation mails them
  again. A payment is the usual way back, but someone who lapsed and later reapplied is a
  member again from the moment their application is approved, before any money arrives; left
  on file, the old stamp would suppress the new membership's mail indefinitely. The clearing
  is bookkeeping rather than mail, so it happens even under
  `Current.skip_membership_state_email`.
- `overdue_member` does not clear it — that is the same membership falling behind, not a new
  one — and neither do `sponsored_member` or `guest_member`, which may end and leave the
  member exactly where the cancellation left them.

The membership card on the profile reads the stamp too. `member_cancellation_line` replaces
the card's "Next payment" line with "Cancelled / Active until *date*", because there is no
next payment coming and presenting the paid-through date as one — as a renewal, or once it
passes, as an overdue bill — asks the member for money they told us they were done paying.
The date is `dues_paid_through_at`, the day their last payment stops covering them. A
sponsorship or guest pass granted after the cancellation supersedes it and the ordinary line
returns.

---

## Catching up on filed cancellations

Recharge has been telling us about cancellations since long before the state machine
existed. Each notice was filed as a `subscription_cancelled` payment event, but nothing
consumed it, so the member's standing never moved: they stayed `current_member`, went
`overdue_member` on their own clock, and collected past-due reminders for a membership they
had already ended.

`Membership::CancellationReconciler` walks the filed notices and plays each one forward
from the day it arrived rather than treating an old cancellation as today's news:

```bash
rake membership:preview_cancellations   # dry run — what would change
rake membership:process_cancellations   # apply
```

For each member it takes the most recent notice on file — an older one from a subscription
they already replaced says nothing about where they stand — and:

- Moves them to `cancelled_member` with `membership_state_entered_at` set to the
  cancellation date, then materializes any deadline that has since passed, so a member
  whose paid-through date ran out lands in `inactive_member` in the same pass.
- Withdraws `payment_past_due` mail still waiting in the review queue. An approved-but-unsent
  reminder is rejected too; `QueuedMailDeliveryJob` re-checks the status before sending.
- Suppresses state-entry email for the whole run via `Current.skip_membership_state_email`.
  Nobody should get "sorry to see you go" about a subscription they ended two years ago.

Members who lapsed long before anyone processed their notice have no state left to move —
`inactive_member` is where the cancellation would have put them anyway. They still get
`membership_cancelled_at` recorded, which is the whole point: it is the only thing that
stops the lapse email finding them.

It leaves alone anyone who paid or opened a new subscription after cancelling, anyone whose
cancellation is already recorded, service accounts, and the states a person chose
deliberately (`banned_member`, `deceased_member`, `sponsored_member`, `guest_member`).

Leaving a member's standing alone is not the same as deciding the notice was wrong, and the
two have different consequences for queued past-due mail. A member who came back keeps
their reminders — they may genuinely owe us again. Everyone else loses them: the
cancellation stands, there is simply no state left to change.

A payment on the cancellation day is judged by the same rule as everywhere else: a timed
charge earlier that day is the renewal they cancelled after, and a cash payment that day is
them coming back.

This is also the repair for members a payment wrongly brought back after they cancelled.
They have no payment after the notice, so the reconciler moves them back to cancelled, or
on to inactive if their paid-through date has passed. Run the preview first.

The live path goes through the same `settle_cancellation!`, so a webhook and a later
reconcile cannot disagree. `Recharge::SubscriptionCancellation` files the payment event
either way — the subscription really did end at Recharge — and then:

- A member already in `cancelled_member` or `inactive_member`
  (`CANCELLATION_SETTLED_STATES`) gets `membership_cancelled_at` stamped and nothing else,
  returning `:noted`. Skipping the stamp would leave the notice for a rake reconcile
  to find, and the lapse email chasing them until it ran.
- A `banned_member`, `deceased_member`, `sponsored_member`, or `guest_member` is left
  entirely alone, returning `:state_locked` with no journal entry, so a billing notice never
  overrides a decision a person made.

Both the event and the stamp are dated from the subscription's own `cancelled_at`, not from
when the notice was read.

Until a notice is reconciled, `PaymentOverdueEligibility` skips members whose most recent
cancellation is newer than their last payment. That keeps the reminders quiet if a webhook
goes missing and the sync's lookback window closes before anyone notices.

---

## Settings

Settings → Membership settings, stored on the `MembershipSetting` singleton:

| Setting | Default | Effect |
| --- | --- | --- |
| `new_member_grace_period_days` | 14 | How long a trained member has before their first payment is expected |
| `new_member_expiry_days` | 90 | How long an approved member who never trains stays active |
| `payment_grace_period_days` | 5 | How long past their dues date a member stays `current_member`, so a payment has time to process and sync |
| `overdue_grace_period_days` | 30 | How long past the same dues date a member keeps access |
| `reactivation_grace_period_months` | 12 | How long a lapsed member can resubscribe without reapplying |
| `building_access_training_topic_id` | — | Which training topic triggers `grant_building_access!` |

Reminder timing is **not** here. Settings → Reminders owns it, one cadence per reminder on
`ReminderSetting` — see [notifications.md](notifications.md#reminder-cadence). The overdue
and orientation reminders used to keep their delay and repeat on `MembershipSetting`; those
columns are gone, and their values were migrated into the cadence.

Building access used to be found by matching `LOWER(name) LIKE '%building access%'`, which
meant renaming the topic silently broke onboarding. It is now an explicit setting; if it is
unset, `Training` creation does not advance anyone out of `new_member`.

---

## A member can record it themselves

`Membership::SelfCancellation` is the member-facing caller of `settle_cancellation!`. It is
what **Manage membership** posts, and what the button in a `payment_past_due` email posts.
It does not touch their payments. A charge that arrives afterwards brings them back through
`payment_revives?`, the same as any other cancellation.

The email link is a `membership_cancellation` token, good for 30 days and invalidated when
a payment on or after the last paid-on date is recorded, including one that does not move
that date. Linking an older PayPal or Recharge charge does not, unless a sibling it
attaches is itself on or after that date. A reminder sent before a payment landed cannot cancel
them afterwards. Opening the link does nothing — mail scanners follow links — and the page asks
them to confirm. An overdue member, or a current member whose paid-through date has already
passed, lands in `inactive_member` immediately, because a cancelled member does not get the
payment grace. A member the nightly tick has already moved to `inactive_member` can still
confirm: there is no state left to change, and `note_cancellation!` is what stops the lapse
mail from treating them as someone who quietly stopped paying.

The profile explanation is the `membership_self_cancellation` text fragment. The email
paragraph is part of the `payment_past_due` template (`{{cancel_membership_url}}`), so both
are editable without a deploy.

## Known gaps

- **Cancellation is only detected automatically for Recharge.** PayPal, Ko-fi, and Shopify
  send no reliable cancellation signal, so a member who cancels there goes `overdue_member`
  → `inactive_member` and gets reminders on the way until someone records it. The member
  can record it themselves from Manage membership or from the past-due email, and staff can
  record it from the member page. None of those cancel the payment plan.
- **Recharge cancellations are reconciled on demand, not on a schedule.**
  `Recharge::SubscriptionSynchronizer` only looks back seven days, so a notice missed for
  longer needs `rake membership:process_cancellations`. The eligibility guard keeps the
  reminders quiet in the meantime, but the member's state stays wrong until it runs.
- **Revoking building access training does not move anyone back.** Payment state is
  independent of training, so a `current_member` who loses the training stays current.

---

## Working on this

- Move members with transition methods. Never assign `membership_state`, `active`,
  `membership_status`, or `dues_status` directly, and never reach for `update_columns` on
  them — it skips the guard, the stamp, and the projection all at once.
- In tests, put a member in a state by assigning `membership_state` on creation, or by
  calling the transition that gets them there. Setting `active: false` does nothing; it is
  recomputed on save.
- Adding a state means adding it to `STATES`, giving it a row and the relevant columns in
  `TRANSITIONS`, deciding whether it belongs in `ACCESS_STATES`, and adding both
  projections. The projection maps use `fetch` with a default, so a missed entry degrades
  to `unknown` rather than raising.
