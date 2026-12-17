require 'test_helper'

class MembershipCleanupTest < ActiveSupport::TestCase
  test 'cleanup leaves sponsored members active even with lapsed dues' do
    user = User.create!(
      authentik_id: 'cleanup-sponsored',
      full_name: 'Cleanup Sponsored',
      membership_state: 'sponsored_member',
      is_sponsored: true,
      payment_type: 'sponsored'
    )
    user.paypal_payments.create!(
      paypal_id: 'PP-SPONSORED-OLD',
      transaction_time: 90.days.ago,
      amount: 40.0,
      currency: 'USD',
      status: 'Completed'
    )
    user.update_columns(active: false)

    MembershipCleanup.new(dry_run: false).run

    user.reload
    assert user.active?, 'sponsored members should remain active during cleanup'
    assert_equal 'sponsored_member', user.membership_state
  end

  test 'cleanup revives a cancelled member who paid cash on the cancellation day' do
    cancelled_at = Time.current.change(hour: 15)
    user = cancelled_member('cleanup-cash-same-day', cancelled_at: cancelled_at)
    plan = cash_plan(user, 'Cleanup same day')
    CashPayment.create!(
      user: user, membership_plan: plan, amount: 40, paid_on: cancelled_at.to_date, recorded_by: user
    )

    MembershipCleanup.new(dry_run: false).run

    assert_equal 'current_member', user.reload.membership_state
  end

  test 'cleanup revives same-day cash when a later charge that day sorts last' do
    cancelled_at = Time.current.change(hour: 15)
    user = cancelled_member('cleanup-cash-beside-charge', cancelled_at: cancelled_at)
    plan = cash_plan(user, 'Cleanup beside charge')
    CashPayment.create!(
      user: user, membership_plan: plan, amount: 40, paid_on: cancelled_at.to_date, recorded_by: user
    )
    paypal_payment(user, "PP-SAME-DAY-#{SecureRandom.hex(4)}", cancelled_at - 5.hours)

    MembershipCleanup.new(dry_run: false).run

    assert_equal 'current_member', user.reload.membership_state
  end

  test 'cleanup does not revive a cancelled member with a payment from before they cancelled' do
    user = cancelled_member('cleanup-cancelled', cancelled_at: 2.days.ago)
    paypal_payment(user, 'PP-BEFORE-CANCEL', 5.days.ago)

    MembershipCleanup.new(dry_run: false).run

    user.reload
    assert_equal 'cancelled_member', user.membership_state
    assert_predicate user, :cancellation_recorded?
  end

  test 'cleanup leaves a guest with processor payments and their access date alone' do
    user = User.create!(
      authentik_id: "cleanup-guest-pp-#{SecureRandom.hex(4)}", full_name: 'Guest Payer',
      payment_type: 'paypal', membership_state: 'guest_member', dues_due_at: 3.months.from_now
    )
    paypal_payment(user, "PP-GUEST-#{SecureRandom.hex(4)}", 30.days.ago)
    access_until = user.dues_due_at

    MembershipCleanup.new(dry_run: false).run

    user.reload
    assert_equal 'guest_member', user.membership_state
    assert_equal access_until.to_i, user.dues_due_at.to_i
  end

  test 'cleanup leaves a cash-only guest and their access date alone' do
    user = User.create!(
      authentik_id: 'cleanup-guest-cash', full_name: 'Cleanup Guest', payment_type: 'cash',
      membership_state: 'guest_member', dues_due_at: 3.months.from_now
    )
    plan = MembershipPlan.create!(
      name: "Guest cash #{SecureRandom.hex(4)}", cost: 40, billing_frequency: 'custom_days',
      billing_period_days: 30, plan_type: 'primary', manual: true, visible: false, user: user
    )
    CashPayment.create!(user: user, membership_plan: plan, amount: 40, paid_on: Date.current, recorded_by: user)
    access_until = user.dues_due_at

    MembershipCleanup.new(dry_run: false).run

    user.reload
    assert_equal 'guest_member', user.membership_state
    assert_equal access_until.to_i, user.dues_due_at.to_i
  end

  test 'cleanup preview uses the plan it would match' do
    user = User.create!(
      authentik_id: "cleanup-preview-#{SecureRandom.hex(4)}", full_name: 'Preview Match',
      payment_type: 'paypal', membership_state: 'current_member'
    )
    user.update_columns(
      membership_state: 'inactive_member', membership_plan_id: nil, dues_due_at: nil,
      membership_state_entered_at: 90.days.ago
    )
    paypal_payment(user, "PP-PREVIEW-#{SecureRandom.hex(4)}", 60.days.ago, 500)

    output = capture_io { MembershipCleanup.new(dry_run: true).run }.first

    assert_match(/Preview Match:.*paying \+ current/, output)
    user.reload
    assert_nil user.membership_plan_id
    assert_equal 'inactive_member', user.membership_state
  end

  test 'cleanup keeps a cash-only member and uses the cash payment plan' do
    monthly = membership_plans(:monthly_standard)
    user = User.create!(
      authentik_id: 'cleanup-cash-only', full_name: 'Cleanup Cash', payment_type: 'cash',
      membership_state: 'current_member', membership_plan: monthly, dues_due_at: 30.days.from_now
    )
    six_month = MembershipPlan.create!(
      name: "Cleanup six #{SecureRandom.hex(4)}", cost: 200, billing_frequency: 'custom_days',
      billing_period_days: 180, plan_type: 'primary', manual: true, visible: false, user: user
    )
    paid_on = Date.current
    CashPayment.create!(user: user, membership_plan: six_month, amount: 200, paid_on: paid_on, recorded_by: user)

    MembershipCleanup.new(dry_run: false).run

    user.reload
    assert_equal 'current_member', user.membership_state
    assert user.active?
    assert_equal paid_on + 180.days, user.dues_due_at.to_date
  end

  test 'cleanup revives a cancelled member who paid after cancelling' do
    user = cancelled_member('cleanup-returned', cancelled_at: 10.days.ago)
    paypal_payment(user, 'PP-AFTER-CANCEL', 2.days.ago)

    MembershipCleanup.new(dry_run: false).run

    assert_equal 'current_member', user.reload.membership_state
  end

  private

  def cancelled_member(authentik_id, cancelled_at:)
    user = User.create!(authentik_id: authentik_id, full_name: authentik_id.titleize, payment_type: 'paypal',
                        membership_state: 'current_member', dues_due_at: 20.days.from_now)
    user.update_columns(membership_state: 'cancelled_member', membership_cancelled_at: cancelled_at,
                        membership_state_entered_at: cancelled_at)
    user
  end

  def cash_plan(user, name)
    MembershipPlan.create!(
      name: "#{name} #{SecureRandom.hex(4)}", cost: 40, billing_frequency: 'custom_days',
      billing_period_days: 30, plan_type: 'primary', manual: true, visible: false, user: user
    )
  end

  def paypal_payment(user, paypal_id, at, amount = 40.0)
    PaypalPayment.insert!({ paypal_id: paypal_id, transaction_time: at, amount: amount, currency: 'USD',
                            status: 'Completed', user_id: user.id, created_at: Time.current, updated_at: Time.current })
  end
end
