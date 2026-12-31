# User Guide

Admin-facing notes for MemberZone features.

## Automated reminders

Settings → **Reminders** lists every automated reminder. Each can be enabled or disabled independently. Preview counts and the due-member list are always visible, even when a reminder is disabled.

Each reminder lists every email template it can send, linked so you can jump straight to the copy. Parking notice reminders have eight — permit and ticket copy for each phase. A template that has been disabled is flagged on the reminder, because a disabled template means the reminder sends nothing.

### Setting the timing

Every reminder is timed the same way, by three fields on its card. There is nothing to configure in Membership settings any more.

- **First — N days from …** — when the first reminder goes out, counted from whatever that reminder starts from: the day a member was approved, the day their dues lapsed, the day a permit expires. The card names it. A **negative** number sends ahead of it, which is how parking warns people before their notice runs out.
- **then every — N days** — the gap between reminders after the first.
- **up to — N reminders** — how many to send in total. Leave it blank for no limit.

The parking arrival reminder is one exception. It has one field, **At most once every N minutes**, because it sends when someone badges in rather than on the daily run, and it has no **Send now**.

Training resource updates are the other. That card has one field, **At most every N days**, because it is a digest rather than a sequence: however many topics changed, each person gets at most one email per interval.

Underneath, the card states the cadence back to you in plain English — "Cadence: 5 days after the dues date, then every 7 days, with no limit" — so you can check a change did what you meant before anything goes out.

Two things are worth knowing about how the numbers behave:

- **The gap is measured from the last reminder that actually sent**, not from the start. A run that was skipped, or a message that sat in the review queue for a week, pushes the rest of the sequence back rather than firing several reminders at once to catch up.
- **The sequence starts over when the situation does.** A member who pays up and later falls behind again is back at reminder one. So is a permit that gets a new expiration date.

The **Send now** button runs the reminder immediately against everyone the cadence says is due; it does not skip ahead of anyone's timing.

Every parking permit and ticket email ends with a link to the notice it is about, so the member can open it, add a note, or clear it without hunting through their profile. The link is the `{{parking_notice_url}}` variable, and it points at the member's own view of the notice rather than the admin page. The issued email and every reminder also carry a button that clears the notice. See [Parking notice reminders](#parking-notice-reminders).

A permit or ticket can list **multiple members**. Everyone on the notice sees it on their parking tab, can clear it (unless it requires admin clearance), and receives the issued and reminder emails. When creating a permit, members can add other active members whose profiles are visible to them (search by username). Staff can add anyone when creating or editing a notice. Newly added members receive the issued email when they are put on an existing notice.

### Slack signup reminder

Reminds **active members without a linked Slack account** to join the workspace. The daily job runs at 7:00 AM.

**Timing** counts from application approval. Out of the box the first reminder goes out 7 days after approval and repeats every 14 with no limit. Members without an approved application use their member record creation date instead.

**Email copy** is editable under Settings → Email templates (`Slack Signup Reminder`). The template sends immediately when the reminder runs (it does not wait in the outbound mail review queue).

The reminder only sends when the Slack member source is enabled. **Slack signup reminder — maximum account age (months)**, in Settings → Membership settings, decides who is eligible at all; it is not part of the timing.

### Overdue payment reminder

Reminds members whose dues are past due, and sends the one-off notice when they lapse. Disabled by default — while it is off, neither email goes out. The daily job runs at 7:30 AM.

Nobody is reminded on the day their payment was due. The start offset — five days out of the box — leaves room for a late bank transfer or a retried card to land on its own. The reminders page shows how many overdue members are currently being held back by it. Set the offset to 0 to remind on the day payment was due.

Members who have told us they are cancelling are never reminded, and neither are members whose overdue grace period has already run out — by then the conversation is about reactivating, not paying a late invoice.

The Payment Past Due email includes a button, **I've cancelled my membership**, for someone who already cancelled with their payment provider and is still being reminded because we never heard about it. Shopify in particular does not always tell us a plan was cancelled. The button opens a page that does not sign them in, and the link itself does nothing, because mail programs open links on their own. Confirming marks the membership cancelled and stops the reminders. It does not cancel their payments — they do that with the provider, and a later payment reactivates the membership. The link works for 30 days and stops working once a payment is recorded. Leave `{{cancel_membership_url}}` in the template if you reword it.

The same action is under **Manage membership** on the member's own profile (and while an administrator is viewing as that member). The explanation there is the *Membership self-cancellation* text fragment.

**Timing** counts from the day the member fell behind, and lives on the reminder card: 5 days, then every 7, with no limit. If a member pays and later goes overdue again, the sequence starts over.

Two related settings stay in Settings → Membership settings, and neither is part of the cadence. **Payment grace period (days)** — five out of the box — is how long past their dues date a member's standing still reads Current, so a card retry or a bank transfer has time to clear and be picked up by a payment sync rather than looking like a missed payment. **Overdue grace period (days)** is how long past the same dues date they keep building access; it bounds how long they can be reminded and decides when the lapse notice fires.

All three timings are counted from the dues date, not from each other, so you can change one without moving the others. On the defaults a member who never pays reads Current for five days, gets their first Payment Past Due email on day five, and lapses on day thirty.

**Email copy** is editable under Settings → Email templates (`Payment Past Due` and `Membership Lapsed`), and both are linked from the reminder. Reminders wait in the outbound mail review queue for approval before they go out.

#### The “Membership Lapsed” email

The lapse notice is the last stage of this reminder, not a separate system. The reminder page lays the sequence out in order: the start offset with nothing sent, then repeating Payment Past Due reminders, then the one-off lapse notice when the overdue grace period runs out.

| | Payment Past Due | Membership Lapsed |
| --- | --- | --- |
| Who gets it | Members who are overdue but still have access | Members who have just fallen inactive |
| When | Repeatedly, from the end of the start offset until the overdue grace period runs out | Once, at the moment they become inactive |
| Sent by | The daily 7:30 AM job, and the **Send now** button | The membership state change itself — **Send now** does not send it |

**One switch, one opt-out.** Turning this reminder off stops both emails: an overdue member hears nothing, and nothing goes out when they lapse. A member who opts out opts out of the whole sequence, under **Overdue dues and lapse notices** on their notification preferences.

> Because the reminder ships **disabled**, a new installation sends no lapse notices until an admin turns it on. The reminder page says so in an amber banner while it is off.

A member who ignores every Payment Past Due email eventually runs out of overdue grace, becomes inactive, and gets one Membership Lapsed email. A member who cancelled gets neither — they chose to leave and were told at the time when their access ends.

Members who have not been through building access orientation are left off the **Dues lapsed** report — chasing an invoice is the wrong first conversation with someone who has never been let in. They still get the reminder email if their dues lapse, and they are listed on the **Approved members awaiting orientation** report, so nobody drops out of sight.

### Orientation reminder

Reminds members whose membership was **approved but who have not been through building access orientation**. Disabled by default. The daily job runs at 7:45 AM.

Recording the member's building access training is what stops the reminders: it moves them out of the New member state and off the list. Members whose new-member window has already run out are not reminded — by then they have fallen inactive and the conversation is about rejoining.

**Timing** counts from approval, and lives on the reminder card: 14 days, then every 14, with no limit.

**Email copy** is editable under Settings → Email templates (`Orientation Reminder`). Reminders wait in the outbound mail review queue for approval before they go out.

Which training counts as orientation comes from **Building access training topic** in Settings → Membership settings. If no topic is set, membership state alone decides who is waiting, and the reminders page says so.

**Who is waiting** is listed on the **Approved members awaiting orientation** report (Reports → Building access), with the date each member's application was accepted and how long they have been waiting.

The report is broader than the reminder. A member who paid before booking their orientation is no longer a New member, so the reminder leaves them alone, but they still cannot get in and they still appear here — with their standing shown beside their name so a paying or overdue member stands out from the newly approved ones. They are the reason the report exists: because the Dues lapsed report leaves untrained members off, this is the only list they are on.

### Lapsed member access reminder

Tells **inactive members who have badged into the building** that their membership has lapsed and how to reactivate. Disabled by default. The daily job runs at 8:05 AM.

Having cancelled is not a reason to stay quiet. A member who cancelled and stopped coming has no recent access logs and never comes up; a member who cancelled and is still letting themselves in is precisely who this reminder is for. The only standing that matters is being inactive.

**Timing** counts from the earliest visit we have not mentioned yet: 0 days, then daily, with no limit. In practice that means a member becomes due the run after they badge in.

One extra field sits on this card because the reminder scans a range rather than a single date:

- **Scan back — days** — how far back through the access logs each run looks. Defaults to 1 day, and can be set as high as 90.

A member is emailed **once per batch of visits, however many visits that is**. When a reminder goes out it records itself against every access log entry in the window, so somebody who badged in six times gets one email rather than six, and those six visits are never brought up again. They only become due once they badge in after that — which is why the reminder repeats naturally for someone who keeps coming in, and goes quiet for someone who stops.

Widening the window therefore does not mean more email. It means each reminder covers more ground: set to 7 days, the first run picks up a week of visits in a single message. It is worth widening if the job has been off for a while, or if you want a Monday run to cover the weekend.

The email names the visits it is about, through the `{{access_summary}}` variable in the **Lapsed Member Access Reminder** template — "yesterday", "3 times today", or "6 times between September 1 and September 5" as the case may be. Leave that variable in the copy if you reword the template: without it the email asserts nothing about when the member was here, and hardcoding "yesterday" in its place will be wrong as soon as the window is widened.

The due list shows a **New visits** count per member, so you can see how much a given reminder is about to cover before you send it.

**Email copy** is editable under Settings → Email templates (`Lapsed Member Access Reminder`). Reminders wait in the outbound mail review queue for approval before they go out. A message held for review records the visits it actually described, so visits that happen while it waits are not silently swallowed — they show up in the next reminder.

### Application link reminder

Reminds people who asked for a membership application link but never submitted one. Disabled by default.

**Timing** counts from the day they requested the link: 3 days, then every 3, up to 3 reminders. This is the one reminder that ships with a limit — somebody who has ignored three nudges has decided.

### Parking notice reminders

Warns members before a permit or ticket expires, then follows up afterwards until the notice is cleared. Disabled by default. Members cannot opt out; a ticket is not optional mail.

**Timing** counts from the notice's expiration date, and the start offset is negative: −3 days, then every 7, up to 4 reminders. So a notice expiring on the 10th is warned on the 7th, then followed up on the 14th, 21st and 28th.

**Which of the four emails a member gets depends on where the send falls in the sequence**, not on a fixed date. The one before expiration is the warning. The first one after it says the notice has expired. The **last one in the sequence is the final notice**, and everything between is a follow-up.

> That makes parking the one reminder that needs **up to** filled in. With no limit there is no last reminder, so the final notice never goes out and the follow-ups repeat indefinitely. The card shows a warning if you clear the field.

Changing the interval or the maximum changes which days those four emails land on. Raising the maximum to 6, for instance, adds two more follow-ups and pushes the final notice out by two intervals.

Each notice runs its own sequence, so clearing one has no effect on another. Giving a notice a new expiration date starts its sequence over from the warning.

The issued email, and each of the four reminders, includes a button that clears the notice. The issued email introduces it as the thing to do once the project has been moved; every reminder that follows carries a fresh one. The button works for 24 hours from the moment the email is sent. A message held for review gets its link when it is sent, not when it was queued, so the wait does not use up the 24 hours. The button opens a page where the member confirms. It does not sign them in, and pressing it again — or after the notice was already cleared — does nothing further. Once the button has stopped working, they clear the notice from their parking tab.

The button is `{{parking_clear_html}}` in the HTML body and `{{parking_clear_text}}` in the plain-text body. `{{parking_clear_url}}` is the address on its own, and `{{parking_clear_deadline}}` is the time it stops working, with the time zone. Leave the first two in if you reword the email.

### Parking arrival reminder

Emails a member when they badge in at an outside door and still have an open permit or ticket. Disabled by default. Members can hush it from Notifications; doing so does not stop the expiration reminders above, and it does not stop arrival announcements.

**Timing** is a repeat window in minutes, not the three day fields. Out of the box it is 120 minutes, so a member who comes and goes through more than one door gets one email. Set it to 0 to email every arrival. There is no **Send now**: nobody is due until they actually arrive. The card counts members who currently have open notices, and how many were reminded today.

A notice issued inside the window is left out of the email, because the "issued" message has only just gone out. A notice that already has a clearance request is left out too.

Each notice in the email has its own button. The button opens a page that does not sign the member in; the link itself does not clear anything, because mail programs open links on their own. From that page the member clears the notice, or, when the notice needs staff clearance, asks staff to clear it. The link works for 7 days. **Email copy** is the `Parking Arrival Reminder` template. The list of notices is `{{notices_html}}` in the HTML body and `{{notices_text}}` in the plain-text body — leave both in if you reword it, since the template cannot loop over notices itself.

The same reminder is listed on **Settings → Announcers** as a built-in entry, so that page shows everything that happens when someone arrives. It is not an announcer program and members cannot opt out of the check, only of the email.

### Blank parking permit reminder

Reminds members who took a **blank** parking permit from an access control device (see [Parking permits from access control devices](#parking-permits-from-access-control-devices)) to record what they parked and where. **Ships enabled**, because the device only hands out a blank permit on the understanding that the member fills it in later. Members can opt out.

**Timing** counts from the moment the device issued the permit: 1 day, then every 2, up to 3 reminders. It stops as soon as the permit has a description and location — whether the member used the emailed link, edited it from their profile, or an admin filled it in — and stops if the permit is cleared or expires.

Each reminder carries a **fresh 12-hour link** to the permit form, so these are sent directly rather than held in the outbound mail review queue, where review could outlast the link. **Email copy** is editable under Settings → Email templates (`Parking Permit Details Reminder`).

### Stale application reminder

Tells directors that a membership application has been sitting unreviewed. **This reminder ships enabled** — a review queue nobody is told about is exactly the problem it exists to prevent.

It goes to reviewers rather than to the applicant, so there is nobody to opt out and the card does not offer a **Members can opt out** switch.

**Timing** counts from the day the application was submitted: 7 days, then every 3, with no limit. It stops when the application is reviewed.

### API token expiry reminder

Warns before an API token expires, so a token still in use gets extended and an abandoned one is left to lapse. **This reminder ships enabled** and members cannot opt out of it: it is the only warning before something stops working.

It goes to the token's **contact** — for a member's own token, the member. When the contact is no longer an active member (or a service-account token has none), it goes to everyone who holds *Manage service-account API tokens* instead.

**Timing** counts back from the expiry date: 14 days before, then every 7, at most 3. Extending a token moves its expiry and starts the sequence over.

### Training request reminder

Tells the trainers of a topic that a training request is still waiting. **This reminder ships disabled.** The email that goes out when the request is submitted is separate, and it still goes out whether or not this reminder is on.

It goes to every active trainer of that topic, not to the member who asked. A trainer can opt out under **Training request reminders**; that does not stop the email they got when the request was submitted, and it does not stop the reminder for the other trainers.

**Timing** counts from the day the member asked: 5 days, then every 5, with no limit. Recording the training, dismissing the request, or deleting it stops it, including a reminder that is still waiting for review. A new request starts its own sequence.

**Email copy** is editable under Settings → Email templates (`Training Request Reminder`). Reminders wait in the outbound mail review queue for approval before they go out.

### Training resource updates

Tells everyone trained in a topic, and everyone who can train it, when that topic's documents or links change. **This reminder ships disabled.**

It covers a link or document being added, edited, or removed, and a linked page whose contents change. Pages are checked once a day. A page has to look the same on two checks in a row before anyone is told, so a page that changes on every load stays quiet. Pages the server cannot read (a private address, a login wall, a file that is too large) are marked on the topic page for the people who edit its links, and they are not described as updates.

Each person gets **one email** covering every topic they train or are trained in, and the whole installation sends that digest **at most once per interval** — 7 days out of the box. Someone only hears about changes from after they were trained, or after they became a trainer. The email says what changed. It does not say who made the edit.

**Send now** sends whatever is waiting and starts the interval over. While the reminder is off, changes are not recorded and pages are not checked, so turning it on does not produce a catch-up email.

**Email copy** is editable under Settings → Email templates (`Training Resource Updates`). The digest waits in the outbound mail review queue. Members can opt out under **Training document and link updates**.

## Application backlog on the admin dashboard

The admin dashboard's **Applications** column draws every application still waiting on a decision as one bar, with the total above it:

- **Green** — open applications submitted within the overdue window.
- **Red** — open applications waiting longer than that.
- **Yellow** — applications held for review (Under review or Needs review), however old.

Click a segment or its legend line to open the application list filtered to that group. The window is **Application overdue after (days)** in Settings → Membership settings, seven days out of the box. When nothing is pending the column reads *All caught up*. The column only appears for people who can view the application queue.

## Parking permits from access control devices

Access control devices — a kiosk by the door, say — can issue parking permits for the member who badges in. A device calls the Member Zone API with a [service account token](#service-account-tokens-and-administration):

1. Create a service account for the device, and give it a role that confers *Issue permits for members who badge in at a kiosk* (`parking.issue_for_members`). That privilege lets the device act for whoever badges in, and nothing more — it cannot see or change other parking notices.
2. Under **Settings → API tokens**, create a token for the service account with the `parking.issue_for_members` scope, and choose a contact to be warned before it expires. The token is shown **once**; copy it into the device's configuration then. Suspending or revoking the token stops the device at once, and the token list shows when it was last used.

The device calls `POST /api/v1/parking/permit_requests` with `Authorization: Bearer mz_…`, identifies the member by `rfid`, `username`, or full `email`, and picks a `mode`:

- **`link`** — the member is emailed a link to a form where they describe the permit, pick an expiry of up to 2 weeks, and print it. The link works for **12 hours** and does **not** sign them in to Member Zone; it reaches only that one permit. Nothing is created until they submit.
- **`blank`** — a permit is issued straight away, valid for 2 weeks (the self-service maximum), for the member to hand-write. They are emailed a 12-hour link to record the details online, and the [blank parking permit reminder](#blank-parking-permit-reminder) follows up until they do.

A blank permit can also be printed on one of Member Zone's printers in the same request — the default printer, or one the device names.

The device gets back JSON with the member's name and, for a blank permit, its id and expiry — enough to print a blank permit with the name on it. The form link itself only ever goes to the member's inbox. Banned and deceased members are refused, as are members with no email address when the mode is `link`.

Permits issued this way show up on the member's profile like any other, and record which device issued them.

## Core groups

Core groups are lists of members that applications can share, instead of each application keeping its own copy of the same people. The built-in ones — active members, admins, unbanned members, all members, and a trained / can-train group for each topic — fill themselves. A custom one, such as a trusted-admins list, is people you add by hand.

Open **Settings → Core groups and Authentik naming**. **New core group** asks for a name. The Authentik name is filled in from that name under the members prefix, for example `ctrlh:org:members:trusted-admins`. Add and remove members on the group's own page.

To use a core group from an application, edit that application's group, choose **Sync with group**, and pick the core group. The application group copies the core group's members into its own Authentik group, the same way it already copies another application group. A core group that an application still uses cannot be deleted; the page names the groups that use it.

The same settings page lists the built-in groups and the Authentik prefixes. **Edit naming**, **Login branding**, and **Provision core groups** sit beside **New core group** on a wide screen, and fold into the **⋯** menu on a narrow one. Provision creates any missing built-in groups and syncs them to Authentik.

## List pages

The pages that list things — members, Authentik and Slack accounts, membership applications, incident reports, access logs, parking notices and each of the payment sources — are all built the same way, so learning one teaches the rest.

Under the page title is a line saying how much you are looking at. Below that are the filters, in one of two shapes. A **row of counted tiles** is a set you pick between: clicking **Unlinked** shows only those, clicking **All** goes back. **Rows of chips**, each with a label on the left, are filters that stack: pick a membership state and a payment plan and you get members who are both, and clicking a chip you already have on turns just that one off. A strip appears above the list naming everything it is narrowed to, with **Clear filters** to drop the lot.

The search box narrows the list as you type. On the longer lists it searches on the server, so it reaches every record rather than only the page in front of you; on short ones it filters the rows already on screen. Email addresses are encrypted, so a search matches only a **whole** address, never part of one.

Rows that still need someone to do something — a payment nobody has linked to a member, a badge scan with a name but no account — are tinted and carry the button that deals with them. When a list comes back empty it says whether nothing matched your filters or there is nothing there yet.

## Payment lists

**Payments** in the navbar lists each source separately — PayPal, Recharge, Ko-fi and cash — and the four pages work the same way. Settings → **Unmatched Recharge** lists subscriptions and failed charges that match no member; paste the member's email to link one. Linking stores the Recharge customer id and re-runs cancellation or payment handling for those records.

The counts across the top are the filters: click **Unlinked** to see only the payments nobody has tied to a member yet, **All** to go back. An unlinked row is tinted and carries a **Link member…** button straight to the payment, so the page lists the work rather than just the history. PayPal adds a second row of filters for the plan-matching side of things: payments **matching a plan**, and the **unmatched subjects** that need a plan before they count as dues. Cash has no processor to reconcile against, so its filters are periods instead: **This month** and **This year**.

The search box takes a transaction or charge ID, a payer or member name, a plan, a note, or a status, and narrows the list on the server as you type — so it searches every payment, not just the page in front of you. Email addresses are encrypted, so a search matches only a **whole** address, never part of one. The count line under the page title always describes what you are looking at: the number of payments shown and what they add up to.

Payment lists never show a payer's email address. Open a payment to reveal the contact details behind it.

When a Recharge charge is failing, the membership card says **Payment failing** and, if Recharge has scheduled one, the next retry date and attempt count. A refund is recorded on the payment and flagged in the journal; it does not change membership standing on its own. Settings → Payment processors → Recharge shows the last accepted webhook and a **Check now** button for the registered topics.

## Member notification preferences

Members manage optional email and Slack reminders from **Notifications** on their dashboard (or **Profile → Notifications**). Every notice type is listed; required notices (membership status changes, parking tickets issued, account security) appear grayed out and cannot be turned off. Staff who receive audit log alerts also see an *Audit log alerts* row they can switch off.

The tabs above your message inbox and message details return you to your own member dashboard, profile, and notification preferences. Opening an unread message updates the unread count immediately.

Optional reminder categories can also be disabled per category on Settings → **Reminders** via **Members can opt out**. Parking permit and ticket reminders default to mandatory, as does the stale application reminder, which goes to reviewers rather than to members.

Applicants without an account can opt out from links in application reminder emails. Opted-out addresses are blocked at the apply gate until an admin removes the opt-out under Settings → **Email opt-outs**.

## Audit logs

**Audit** in the navbar lists log entries collected from external sources, newest first. Each source is a filter pill; **Unexplained** and **Alerted** narrow the list further, and you can search the text of an entry or limit it to a date range. You only see the sources you have been given access to.

Open an entry to read it in full. Anyone who can read an entry can add an **explanation** — the context for whoever reads it later (for example, “planned door test”). The entry records who explained it and when. Log entries themselves can never be edited or deleted.

### Setting up a source

Administrators (and anyone with *Configure audit log sources and alert rules*) use **Settings → Audit log sources**:

1. **New source.** Give the path to the program, any arguments, and any environment variables it needs (API tokens and the like — these are stored encrypted). Choose how often it runs. Optionally attach a training topic: members holding the *Audit log reviewer* role through that topic can then read, explain and be alerted about this log.
2. **Test run** shows what the program prints and how it would be stored, without saving anything. **Run now** queues a real run.
3. **Alert rules.** Add a name and a regular expression. When a *new* entry matches, the people responsible for the log get one email per run listing the matches. Rules can be turned off or removed at any time.

The run history on the source's page shows each run's status, how many entries were new, and anything the program wrote to its error output. A source that has entries cannot be deleted; disable it instead.

Alert emails can be turned off under **Notifications** (the *Audit log alerts* row appears only for people who receive them). See `docs/audit-logs.md` for how programs are written.

## Your profile

The first time you set up your profile, the wizard walks you through its five steps in order (Basic Info, About You, Links, Interests, Visibility), starting with Basic Info. The step names across the top show where you are, but you can't click them yet.

Once you've finished, **Update your profile** on your dashboard brings you back to the same wizard. Now each step name across the top is a link, so you can go straight to the part you want to change, such as your interests, without stepping through the rest.

## Arrival announcements

### Choosing your announcements (members)

On your profile's **Visibility** step, switch on **Announce arrivals** and tick where you'd like to be announced, for example a post in a Slack channel. Switching it on ticks every announcer for you if none are ticked yet; untick any you don't want. If you save with none ticked, every announcer announces you. When you badge in at an outside door we announce you using the name you chose to be greeted by. We never announce when you leave, and we won't announce you again for a while if you badge through more than one door. Switching **Announce arrivals** off pauses everything and remembers what you ticked. If you chose "Don't greet me", nothing is announced.

### Setting up announcers (administrators)

Administrators (and anyone with *Configure arrival announcers*) use **Settings → Announcers**:

1. **Outside doors.** Tick the access log locations that are ways into the space. Nothing is announced until at least one is ticked.
2. **New announcer.** Name it (members see the name and the description), choose the program, and add the environment variables it needs, such as a Slack bot token. These are stored encrypted. **Don't announce the same member again for** sets the quiet period after an announcement; it defaults to 120 minutes.
3. **Send test announcement** runs the announcer for you, marked as a test, even while it's disabled. **Recent runs** shows each run's result and output.
4. **Members who opted in**, below the list of announcers, shows everyone with **Announce arrivals** switched on, including members who ticked no announcer, with the announcers each chose and, if they won't be announced, why (no announcer chosen, inactive membership, "Don't greet me", and so on).

The paragraph members see under **Announce arrivals** is the *Announce arrivals (profile help text)* text fragment. See `docs/announcers.md` for how programs are written.

**Parking arrival reminder** appears on the same page as a built-in entry. It emails members who arrive with an open permit or ticket, including members who have not opted in to being announced. Turn it on, set how often it may repeat, and let members hush it from **Settings → Reminders**. See [Parking arrival reminder](#parking-arrival-reminder).

## Credentials

### Requesting a credential (members)

**Your credentials** on your dashboard lists the API keys and app passwords issued to you, and the systems you can request one from. Each system shows why you cannot request one if that is the case (for example, training you still need, or that you already have the most allowed).

1. Choose a system and, if you like, say what it is for ("laptop CLI").
2. **Request credential.** The next page shows the new secret **once**. Copy it somewhere safe before leaving; we keep only its first and last four characters, so we cannot show it again. If you did not save it, revoke it and request a new one.
3. Afterwards the list shows each credential as `abcd…wxyz` (things that are not secret, like a client ID, are shown whole), its status and when it expires.

**Replace** issues a new credential and revokes the old one in one step. **Revoke** switches one off at once.

Your credentials are revoked automatically when your membership stops being active. If your key access is paused they are paused too, or revoked when the system cannot pause them. Reactivating your membership does not bring them back; request new ones. We email you a week before a credential expires, when it expires, and when we revoke any. You can turn these emails off under **Notifications** (*Credential notices*).

### Administering credentials

- **Settings → Credential providers** (needs *Configure credential providers*). **New provider**: choose the program from the list, add arguments and environment variables (API tokens, stored encrypted and never shown again — leave the box blank when editing to keep them), optionally require training topics (a member needs all of them), set the most per member, and choose whether members can request their own. Saving asks the program what it issues. The provider's page shows the schema, health, recent runs and the buttons **Check health**, **Refresh schema**, **Disable**, **Revoke all** and **Delete** (only for a provider that has never issued anything).
- **Admin → Credentials** (needs *View every issued credential*) lists every credential with filters for provider, status, member and "expiring in 14 days". **Revoke** needs *Revoke any member's credentials*. **Issue for member** and **Rotate** need *Issue and rotate credentials for members*: enter the member's full email address; you will see the secret once and must give it to them yourself. You cannot issue or rotate while viewing as a member.
- Providers and revocations that need attention appear on the settings page, the admin dashboard and the urgent digest. A revocation that fails is retried daily, backing off up to a day.

See `docs/credentials.md` for how programs are written, and the `Credentials administrator` role for the four `credentials.*` privileges.

## API tokens

API tokens let scripts, devices, and integrations use the Member Zone API. A token is sent as `Authorization: Bearer mz_…`; the API reference is at `/api/v1/openapi.json`.

### Your own tokens (members)

**API tokens** on your dashboard lists your tokens. **+ New token** asks what it is for and what it may do — you can only tick things you can do yourself, and a token never does more than its ticks *or* more than you can do at the moment it is used. The next page shows the token **once**; copy it before leaving.

Each token lasts the maximum lifetime (365 days unless changed) and we email you two weeks before it expires. **Extend** pushes the expiry out again and keeps the same token, so whatever uses it needs no change — this works on an expired token too. **Suspend** stops a token until you **Resume** it; **Revoke** stops it for good. While your membership is not active your tokens are refused, and they work again if you come back.

### Service account tokens and administration

**Settings → API tokens** (needs *Manage service-account API tokens and see every token*) lists every token, with filters for tokens expiring within 30 days, tokens with nobody to remind, suspended, expired, and revoked, and for member versus service-account tokens.

- **+ Service account token** makes a token for a device or integration. It belongs to the service account rather than to you, so it keeps working when you leave. The service account can only use privileges it holds through its roles, like any member, so give it a role first. Choose a **contact** to be warned before it expires.
- **Edit** renames a token or reassigns its contact. To change what a token may do, create a new one and revoke the old.
- **Extend**, **Suspend**, **Resume**, and **Revoke** work on any token from here.
- **Token lifetime** sets the maximum lifetime in days. New tokens and extensions use it; existing tokens keep their expiry.

Tokens cannot be created or changed while viewing as a member.

## Recording training

**Record training** (from the dashboard or the training catalog) records a class in three steps:

1. **Topics.** Pick one or more. Only topics you may train in, or appoint trainers for, are listed.
2. **Members.** Search by name, email, or username, or use **Paste list** for a whole class. Each member's row shows what will happen in every selected topic: *train*, *make trainer*, or a greyed-out *already trained* / *already a trainer* that will be skipped.
3. **Record as.** **Trained** records a training in each topic. **Trainer** lets the members train others in those topics, and records their own training first if it is missing. Trainer is shown only to people who can appoint trainers (admins, directors, and stewards for their subtopics); topics you can't appoint trainers for are greyed out while it is selected. Set the date. Administrators also set **Trainer** — the person who ran the session. That field is not shown to anyone else, and a trainer recording a class is always recorded as themselves.

The bar at the bottom totals it (for example, *4 members × 2 topics → 6 trainings, 2 skipped*) before you submit. Inactive members can be included; you'll be asked whether to email them. Banned members are always skipped.

**Add training** on a member's profile (Training & access) records one topic for that member. Administrators pick the trainer in that menu before choosing the topic. The training record and the journal line both name that trainer; the journal's "by" column stays the administrator who entered it. Anyone else using Add training is recorded as themselves. The Train button on a topic page does not ask for a trainer.

When an administrator names someone else as the trainer, that person gets a message saying they were named, and every other active trainer for the topic gets a message naming who was trained and by whom. The member still gets the usual training email. The administrator who entered it is not messaged, and inactive trainers are left out except the person named as the trainer, who is told either way. Naming yourself does not send these messages. Appointing a trainer sends the same messages when that appointment also records a training under someone else's name.

To take away a trainer capability, use the member's profile (Training and access) or the topic's page.

### Pausing training

A member's training in a topic can be put on hold without deleting it — after a safety concern, say. Admins, the topic's trainers, and members trained in the topic's parent topic see **Pause** next to each trained member in the topic's **Trained Members** list in the training catalog and on the topic's page. Pausing asks for a reason, which is stored, written to the member's journal, and included in the email the member gets.

While paused, the member is left out of the topic's trained-in Authentik groups and its `trained_on` attribute, and is not synced to access controllers that require the topic. The privileges the topic's roles confer through training are suspended, and credential providers that require the topic refuse new credentials (existing credentials are left alone, as when training is removed). The list shows a **Paused** badge (hover for the date and reason) and a **Resume** button, which restores access and emails the member. Only an admin can pause or resume their own training. Both emails are editable templates (*Training Paused*, *Training Resumed*) and fall under the member's *Training records* notification setting.

### Public view of the training catalog

Admins, trainers, and stewards (members trained in a topic that has subtopics) see more of the training catalog than other members. **Public view** at the top of the catalog shows it as a member who is none of those would see it: unoffered topics, admin columns, edit links, Record training, pause controls, and hidden rosters drop away, and a banner says public view is on. It stays on as you open topic pages and come back, until you click **Public view** (or **Turn off** in the banner) again or sign out. Opening a topic members can't see while it is on takes you back to the catalog. Sending a message to trained members still sends it from you.

## Training requests

A member's request shows on the dashboard of every trainer for that topic, under **Training requests for you**. The same open requests are on **Training**. Each topic row has an **Open** count: administrators see every topic, and a trainer sees a number only for topics they train. The requests themselves are listed above the topics (who asked, which topic, and when). A row opens the response page. There are only a handful open at a time, so the list is the whole queue.

Replying does not remove it. The request stays there for every trainer of the topic, with a line naming who already replied, until one of two things happens:

- **Mark as trained** records the training. The request then leaves every trainer's dashboard, and the member sees it under Training as completed.
- **Dismiss** removes it without recording training. It leaves every trainer's dashboard. The member is not marked as trained and can request the topic again.

## Topic resources

Each topic's page in the training catalog ends with **Resources**, after Trainers and Trained members: the topic's links and the documents you are allowed to open. Trained members are listed only when the topic allows it, or when you are an administrator or trained in the topic's parent — see [Trained members and contacting them](#trained-members-and-contacting-them).

People who hold *Edit topic resource links* for a topic (Area leads and curators get it through their role, and it reaches that topic's subtopics) can add, edit, and remove links right there. **Edit** opens the link in place, and **Remove** sits beside it. People who can manage the topic's documents (trainers for it, or holders of *Manage topic documents*) get **Add document** and an **Edit** button on each document. Changes bring you back to the topic page.

When training resource updates are enabled, each link also says when its page was last checked, when the contents last changed, or that the page can't be read. Members who cannot edit the links do not see that.

Stewards and curators can reach every topic they look after, even ones not offered to members: a topic shows up in the catalog, and its page opens, for anyone who holds *Edit topic resource links*, *Manage topic documents*, *Edit topic descriptions*, or *Create subtopics* for it (or for its parent topic). The same people get the **Edit** button at the top of the topic page, which opens the topic's settings limited to what their role covers.

## Training agreements

A training topic can have one agreement: short statements, grouped into sections, that a trained member will eventually have to check off before that topic counts as active for them. Members are not shown agreements yet, and checking the lines does not change anyone's training. This is for the people who write them.

An agreement belongs to one topic. A topic's direct parent is who manages it: anyone trained in the parent topic can create, edit, and delete the agreement for each of that parent's subtopics. Administrators can do the same for every topic, including topics that have no parent. Being trained in a grandparent does not extend to topics nested another level down.

Open the topic in the training catalog, or the topic's edit page. **Add agreement** starts a draft with one untitled section. A single section does not need a name. Once there are two or more, each section needs a name. **Up** and **Down** set the order. Item text is edited with the same rich text editor as email; emphasis, lists, links, and headings are kept.

Each agreement has a status:

- **Draft.** Only the people who manage it can see it.
- **Test.** Trainers for that topic can see it too.
- **Published.** Same audience as test, for now. Members still do not see it.

**Required** means members will have to agree once enforcement is turned on. **Informational** is documentation: the lines can still be checked, and checking them is optional. A section, or a single item, can be marked **Trainers only**. A trainers-only section applies to every item in it. Those lines are shown to the people who manage the agreement and to that topic's trainers.

**Trainers can edit** lets that topic's trainers change sections and items on a test or published agreement. They cannot delete the agreement or change its status, whether it is required, its grace period, or this setting. While the flag is off they can view a test or published agreement and check lines, but not edit them. Trainers never see a draft.

Checks are personal. Each person who can open the agreement gets a checkbox per line, and the system remembers what they have checked. Unchecking clears it. Editing an item's wording clears every check on that line.

**Grace period** defaults to 30 days and can be set from 0 to 365. It does not run while the agreement is a draft or test, while it is informational, or while enforcement is off. The count starts on the later of the day it was published and the day an administrator turned enforcement on. Turning enforcement off and on again restarts it.

Enforcement is the **Require members to agree** switch under Membership Settings. While it is off, an agreement can still be marked required. Nothing reads the resulting date except the agreement page: training is not blocked.

People who can see an agreement find it in two places. On their profile, under **You're trained on**, each topic they are trained in lists the agreement when they can see it. An agreement on a subtopic is listed under the parent topic unless they are also trained in the subtopic, in which case it is listed there. The training catalog shows an **Agreement** link on the topic's row, and an Agreement section on the topic's page.

## Enforced topics

A topic can be marked **enforced**: the space requires members to be trained in it before they use what it covers. Member Zone does not act on this flag. Nothing is granted or blocked because of it, and building access is unchanged. It exists so members can tell which training is required. Enforced topics carry an **Enforced** badge in the training catalog, on the topic's own page, and in the admin topic list. Hovering over the badge explains what enforced means, and the topic's page shows the same explanation under its name. The default says the requirement is enforced in software: using the equipment requires signing in as someone trained in the topic. The wording is the **Training: Enforced topic explanation** text fragment, editable under Text Fragments.

Administrators can set or clear the flag, and so can anyone trained in the topic's direct parent. A steward trained in *Steward — Woodshop* can mark *Table saw* enforced. The control is the **Enforcement** card on the topic's page in the training catalog, and on its edit page.

Each change asks whether to email members about it. The options are no email, the active members trained in the topic, or all active members. The email is the **Training Enforcement Changed** template. It goes through the mail queue like other member email, so it waits for review unless the template is set to send immediately. If the flag is changed back before the emails are queued, none are sent.

## Trained members and contacting them

A topic can let members see who is trained in it, and message those people, from its page in the training catalog. Both are off until someone turns them on.

On the topic's edit page (needs *Manage training topics*):

- **Show trained members.** Anyone who can open the page sees the names of the active members trained in it.
- **Let members contact them.** Anyone who can open the page gets **Message trained members**, which sends one message to each of those members. Replies come back in Messages.

A topic for the people who run an area is the usual one to turn on. Set Woodshop's stewards as the members trained in *Steward — Woodshop* and turn both settings on there. The training list then shows those names on the topic's row, and **Contact** on that row writes to all of them without opening the topic. The message names those people only when the topic shows them. A topic that allows contact without showing names still has **Contact**, and the message does not list who receives it. The topic does not also have to be offered for training requests. The same names and message are on the topic's page.

Someone trained in a topic can always see, and message, the members trained in that topic's direct subtopics, whether or not those settings are on. A steward trained in *Steward — Woodshop* opens *Table saw* (a subtopic of it) and sees everyone trained on the saw, including members who are no longer active. Holding a topic reaches its own subtopics only, not topics nested further down.

A name is a link to that member's profile when their profile is visible to other members or to the public. Administrators always get the link. A private profile shows as a name with no link. Trainers follow the same rule.

The message goes to active members and skips the person sending it. Members who are no longer active are left out of the message, and out of the list other members see.

## Asking a topic's trainers

**Ask trainers** on a topic's row in the training list, or in the Trainers box on the topic's page, sends one message to each of the topic's active trainers — to ask when the laser is free, say, without requesting training. It sits beside **Request**, which is still how you ask to be trained. Anyone who can see the topic can use it; no setting has to be turned on, because trainers are already named on every topic page. The dialog names who will receive it. Replies come back in Messages.

The row has no **Ask trainers** when the topic has no active trainers, or when you are its only trainer. Messages from the training list, to trainers or to trained members, are limited to 10 an hour.

## Membership states

A member's standing is a single state, shown on their profile and filterable on the member list. Members in an **Active** state can get into the building; the rest cannot.

| State | Access | What it means |
| --- | --- | --- |
| New member | Yes | Application approved, waiting on building access training |
| In grace period | Yes | Trained, inside the window before their first payment is expected |
| Current | Yes | Paying and up to date — the ordinary case. Stays Current for the payment grace period past their dues date, so a payment still clearing does not read as a missed one |
| Overdue | Yes | Behind on dues, still inside the overdue grace period |
| Cancelled | Yes | They told us they are leaving; access runs to the end of what they paid for |
| Inactive | No | Lapsed, cancelled and past their paid-through date, or approved and never trained |
| Guest | Yes | Slack and software access, no dues |
| Sponsored | Yes | Membership covered by someone else, no dues. Payments are recorded but do not change this standing. The membership card shows an access end when one was set, never a payment or an overdue notice |
| Banned | No | Access revoked by an admin |
| Deceased | No | — |
| Undetermined | No | A legacy import nobody has matched to a real membership yet; shows up in the data-quality reports. A member who simply never paid is Inactive, not Undetermined |

Members move between states on their own as payments arrive, deadlines pass, and training is recorded. The nightly job at 4:00 AM applies anything that came due overnight.

Only a payment makes someone Current. To mark a manually billed member as paid, use **Mark Dues Received** on the manual payments page or record a cash payment; both record a cash payment for them. A paying member you onboard without collecting cash starts as a New member until their first payment arrives.

A cash payment is counted on the plan it was paid against, which can run longer than the member's usual plan. A later, smaller payment does not shorten time already paid for. On the membership card, that plan is the one they see. A paying member's card shows the next payment date. A sponsored or guest member's card shows "Access through" when their access has an end date, and no date otherwise.

A member who cancels stays Cancelled until their paid-through date, then becomes Inactive. They come back only for a payment made after they cancelled. A card or PayPal charge has to come after the cancellation itself, so the renewal someone cancels straight after does not bring them back. A cash payment dated on the cancellation day or later does.

Members can record that cancellation themselves, from **Manage membership** on their profile or from the button in a Payment Past Due email. That updates our records only. It does not cancel the payment plan, which they manage with their payment provider. A member who is already overdue loses access when they confirm, because the date they paid through has passed. One who is still covered keeps access until that date.

People with an application in progress are not on this list at all — they have no member record until an Executive Director approves them, which creates the record as a New member. Pending applications live under Membership applications.

### Members we find rather than admit

Some member records get created without anyone knowing whether the person pays: found on Slack, named on a badge scan that matched nobody, or entered on the first screen of the onboarding wizard. The **Inactive synced as active** button at the top of the member list decides where those records start.

With it **On**, they are created as New members, so they have access while someone works out who they are, and they drop to Inactive on their own after the new-member expiry if no payment ever turns up. With it **Off**, they are created Inactive straight away. Linking a payment overrides this immediately either way.

### Changing a member's state by hand

Most of the time you should not need to. The actions on a member's profile — Ban, Mark deceased, Sponsor, Record cancellation, Grant guest access — move them correctly and send the right email.

The state dropdown on the member edit form overrides all of that and puts a member anywhere. Use it to correct a record that is genuinely wrong, not to work around a state you disagree with; the automatic transitions will move them back the next time something happens.

### Emergency access override

Ticking **Emergency active override** on a member gives them access regardless of their dues. It does not apply to banned or deceased members, and it is shown as a banner on their profile so it does not get forgotten.

## Add-ons

Add-ons are things a member holds in addition to membership: a locker, a storage bin, a shelf. They are configured in the catalog, and each one a member holds is a separate row. Ending one keeps the row and marks it ended. Nothing ends on its own when a membership lapses.

### Catalog

Settings → **Add-on catalog** (privilege `add_ons.manage`).

Each add-on has a name, a category, and a description. Category is free text; the form suggests categories already in use.

**Approval.** Immediate add-ons are active as soon as a member adds them. Add-ons that require approval stay pending until someone approves or declines them.

**Enabled.** An enabled add-on is one members can add. Disable it to stop new requests. Anyone who already has it still sees it on their account, and it stays on the member add-ons list. Staff can still assign a disabled add-on.

**Identifier.** An add-on can need no identifier, a value the member types (a locker number, with an example shown as the hint), or a unit picked from inventory. Inventory units are added one at a time or as a range such as `1-40`. Deactivate a unit instead of deleting it. A unit that someone holds cannot be given to anyone else until that holding ends. Labels and typed identifiers are compared without regard to case, so `b-12` is the same locker as `B-12`. Asking for one that is already in use is refused.

**Payment.** Cost starts as **TBD** until you mark the add-on free or attach a supplementary plan. Tick one or more supplementary plans to offer ways to pay. The price is the plan's price, so two plans can cost different amounts. The plan a member chose is what that holding costs. A holding with no plan stays TBD even after plans are added later.

The catalog lists how many people currently hold each add-on, and for inventory add-ons how many units are in use.

### Reviewing what members hold

**Add-ons** in the payments navigation, and Settings → **Member add-ons** (privilege `add_ons.assign`). The count next to the name is the number of requests waiting for approval.

The list shows pending and active holdings, pending first. Filter by category, add-on, status, payment, or members who are not active. A warning dot marks a holding whose member is not an active member. Payment is **Paid**, **Unpaid**, **Payment stopped**, or **Not tracked**. Export CSV downloads the filtered list and includes the payment column.

**Recheck payment** on a row runs the match again for that member. Pending requests keep Approve and Decline instead; approving or ending a holding rechecks payment on its own.

Two panels sit above the list when they have anything to show. **Paying, nothing claimed** names members whose Shopify subscription pays for an add-on they have not added. **Unlinked subscriptions** are active Shopify subscriptions that match no member; paste the member's email to link one. Linking also stores the Recharge customer id when the member does not already have one.

Approve or decline a pending request from the list. Approving emails the member and, when they chose a plan, attaches that supplementary plan to their account. Declining emails them and does not attach a plan. The plan stays on the account while any other active add-on still uses it, and comes off when the last one ends.

On a member's profile, the Add-ons card assigns an add-on, edits the identifier or payment option, and ends a holding. Assigning something that would otherwise need approval starts it active. **Complimentary**, under Payment on that form, gives this member the add-on without a charge. It is there for every add-on, including one that has no price yet. The holdings list shows Free in the plan column for a complimentary holding and for an add-on whose catalog cost is free. It is the same catalog entry, so a locker or shelf already held, including a complimentary one, cannot be given out again. Members cannot mark their own add-on complimentary. Payment tracking leaves a complimentary holding alone.

On the add-on itself, **Complimentary groups** names groups whose members are not charged. Adding someone to one of those groups turns complimentary on for an add-on they already hold, and removing them from the last such group turns it off. Either change emails them. Joining a group does not assign a unit. Adding one, changing it, or removing it emails the member and writes a journal entry that names the add-on, the identifier, the cost, and each field that changed. Staff notes are in the journal and not in the email. Members can turn the emails off under Notifications.

When a holding is paid through Shopify, the card says so and names the subscription, its price, and the next charge. Payment needed and payment stopped show on the card as well. Ending an add-on is still a staff action: a stopped payment does not remove the add-on.

### Your add-ons

On your own profile, **Your add-ons** lists what you hold and anything still waiting for approval, with the identifier and the cost (Free, TBD, or a price). An add-on that has been disabled still shows here when it is already on your account.

**Add an add-on** lists the add-ons that are enabled. You type an identifier, pick a free unit, or skip that step, depending on how the add-on is set up. If there is more than one way to pay, you choose one; a single option is shown; otherwise the page says Free or TBD. A locker number someone else already holds, in any capitalization, is refused.

After you submit, the page shows a payment link when the plan has one and Shopify is not already paying for it. **Paid via Shopify** means a subscription covers it, and the pay button stays hidden. **Payment needed** means nothing covers it yet. **Payment stopped** means a subscription used to cover it and no longer does; the add-on stays on your account. A request that needs approval says it is waiting, and you can cancel it. You can end an add-on that is already on your account.

If you are paying for an add-on you have not added, the card says so and links you to claim it. You get an email when an add-on is added, when it changes, and when it is removed, and again when a request is approved or declined. Once the grace period has passed you are reminded to pay for an unpaid add-on, and you are emailed once when a subscription stops covering one. Those use the same add-on notification switch as the other add-on emails. Turn them off under Notifications. Staff notes are not shown.

### Shopify products

Settings → **Shopify products** (privilege `add_ons.manage`). Products appear when a subscription syncs. Each row says whether that Shopify product includes membership, should be ignored, and which add-on plans it pays for, with a quantity. Save a row to recheck everyone subscribed to it.

The admin dashboard lists add-ons that stopped being paid, add-ons unpaid past the grace period, members paying for something they have not claimed, Shopify products that are not mapped, and Shopify subscriptions that are not linked to a member. Unpaid add-ons still inside the grace period are not listed. The grace period is **Add-on payment grace period** under Membership settings. A product with no active subscriber is not a dashboard item; the settings count includes every unmapped product.
