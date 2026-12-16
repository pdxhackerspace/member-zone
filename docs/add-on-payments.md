# Add-on payments

Shopify subscriptions (pulled from Recharge) are matched to add-ons a member holds. The match answers one question per holding: is the member paying, did they stop, or is this holding outside Shopify entirely.

Membership standing is not part of this match. A lapsed add-on payment does not end the add-on and does not change `membership_state`. Staff end an add-on by hand.

## What is stored

`recharge_subscriptions` is one row per Recharge subscription. `recharge_products` is one row per Shopify product and variant pair seen on those subscriptions. `recharge_product_entitlements` says which add-on plan a product pays for, and how many units one subscription unit covers.

Product and variant ids are read from either Recharge shape:

- `external_product_id.ecommerce` and `external_variant_id.ecommerce` (API 2021-11, including charge line items)
- `shopify_product_id` and `shopify_variant_id` (API 2021-01)

The nested ecommerce value wins when both are present. A subscription with neither id is stored and does not create a product. Nothing is matched by price.

Addresses on the stored payload are replaced with `REDACTED`, the same way charges are. The payload itself is not encrypted; the column is queried through a GIN index.

## How a holding is classified

A holding is tracked only when it is active and its add-on and plan are the target of some entitlement. Pending, ended, declined, free, and unmapped-plan holdings stay **not tracked**.

Active subscriptions expand into units: entitlement quantity times subscription quantity. Ignored products add nothing, even if an entitlement row is still there. `includes_membership` records that the product also pays for membership; it does not add add-on units.

Oldest holdings of a plan are covered first (`created_at`, then id). A covered holding is **paid** and points at the subscription that covered it. One subscription can cover several holdings.

A holding that is not covered, and was paid or already lapsed, is **lapsed**. One that was never covered is **unpaid**. Running the match again does not turn lapsed back into unpaid. A failed charge on a subscription that is still `ACTIVE` does not lapse anything.

Units left over after every holding is covered are unclaimed payments, stored on the member as `unclaimed_add_on_payments_count`.

The match runs when a subscription is stored, when an add-on is requested, approved, released, or updated, when a product mapping is saved, and nightly. It also runs for the previous member when a subscription moves from one person to another.

## Reminding

Unpaid holdings wait `membership_settings.add_on_payment_grace_days` (default 7) before the unpaid reminder. The reminder repeats every 7 days until the holding is paid, ends, or the member opts out of add-on email. The anchor is the moment the holding became unpaid, so a new unpaid spell starts the sequence over.

The member is emailed once when a holding moves to lapsed. Both mails use the add-on notification category.

## Tasks

`rake add_ons:reconcile_payments` writes the match. `rake add_ons:reconcile_payments_preview` prints the same changes and writes nothing.

`rake recharge:import_subscriptions` pulls every subscription and stores it, with no `updated_at` window and no membership changes. `rake recharge:backfill_subscriptions` is the older history-only payment-event import and is a different task.
