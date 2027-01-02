require 'test_helper'

module Membership
  class DuesRepairTest < ActiveSupport::TestCase
    # The dates below are fixed, and whether they have passed decides each member's state.
    setup { travel_to Time.zone.local(2026, 10, 15, 12) }

    test 'preview changes nothing' do
      user = lapsed_cash_member

      DuesRepair.new(dry_run: true).call

      user.reload
      assert_equal Date.new(2026, 8, 1), user.dues_due_at.to_date
      assert_equal 'inactive_member', user.membership_state
    end

    test 'restores a cash member whose date ignored the payment plan' do
      user = lapsed_cash_member

      assert_no_difference('QueuedMail.count') do
        DuesRepair.new(dry_run: false).call
      end

      user.reload
      assert_equal Date.new(2026, 12, 28), user.dues_due_at.to_date
      assert_equal 'current_member', user.membership_state
      assert user.active?
    end

    test 'does not email when a corrected date expires a member' do
      user = create_user(membership_state: 'current_member', payment_type: 'paypal',
                         membership_plan: membership_plans(:monthly_standard), dues_due_at: 1.year.from_now)
      user.paypal_payments.create!(
        paypal_id: "PP-#{SecureRandom.hex(4)}", transaction_time: 8.months.ago, amount: 50,
        currency: 'USD', status: 'Completed'
      )

      assert_no_difference('QueuedMail.count') do
        DuesRepair.new(dry_run: false).call
      end

      assert_not_equal 'current_member', user.reload.membership_state
    end

    test 'skips banned, deceased, cancelled, and guest members' do
      banned = create_user(membership_state: 'banned_member', dues_due_at: 1.year.ago)
      deceased = create_user(membership_state: 'deceased_member', dues_due_at: 1.year.ago)
      cancelled = create_user(membership_state: 'cancelled_member', dues_due_at: 1.month.from_now)
      guest = create_user(membership_state: 'guest_member', dues_due_at: 2.months.from_now)
      [banned, deceased, cancelled, guest].each { |user| paypal_payment(user) }
      banned_due = banned.dues_due_at
      guest_due = guest.dues_due_at

      DuesRepair.new(dry_run: false).call

      assert_equal 'banned_member', banned.reload.membership_state
      assert_equal banned_due.to_i, banned.dues_due_at.to_i
      assert_equal 'deceased_member', deceased.reload.membership_state
      assert_equal 'cancelled_member', cancelled.reload.membership_state
      assert_equal guest_due.to_i, guest.reload.dues_due_at.to_i
    end

    test 'does not restore a member who expired after cancelling' do
      user = lapsed_cash_member
      user.update_columns(membership_cancelled_at: Time.zone.local(2026, 10, 1))

      DuesRepair.new(dry_run: false).call

      user.reload
      assert_equal 'inactive_member', user.membership_state
      assert_equal Date.new(2026, 12, 28), user.dues_due_at.to_date
      assert_predicate user, :cancellation_recorded?
    end

    test 'corrects the date when a cancellation is still on file without restoring access' do
      user = create_user(membership_state: 'overdue_member', payment_type: 'cash',
                         membership_plan: membership_plans(:monthly_standard), dues_due_at: Date.new(2026, 8, 1))
      user.update_columns(membership_cancelled_at: 10.days.ago, membership_state_entered_at: Date.new(2026, 8, 1))
      plan = MembershipPlan.create!(
        name: "Repair cancelled #{SecureRandom.hex(4)}", cost: 200, billing_frequency: 'custom_days',
        billing_period_days: 180, plan_type: 'primary', manual: true, visible: false, user: user
      )
      CashPayment.create!(
        user: user, membership_plan: plan, amount: 200, paid_on: Date.new(2026, 7, 1), recorded_by: users(:one)
      )

      DuesRepair.new(dry_run: false).call

      user.reload
      assert_equal Date.new(2026, 12, 28), user.dues_due_at.to_date
      assert_predicate user, :cancellation_recorded?
      assert_not_equal 'current_member', user.membership_state
    end

    test 'lists sponsored members with a past date and does not change them' do
      user = create_user(membership_state: 'sponsored_member', payment_type: 'sponsored',
                         dues_due_at: Date.new(2026, 10, 5))
      paypal_payment(user)

      repair = DuesRepair.new(dry_run: false).call

      assert_includes repair.reviews.map { |result| result.user.id }, user.id
      assert_equal Date.new(2026, 10, 5), user.reload.dues_due_at.to_date
      assert_equal 'sponsored_member', user.membership_state
    end

    private

    def lapsed_cash_member
      user = create_user(membership_state: 'current_member', payment_type: 'cash',
                         membership_plan: membership_plans(:monthly_standard))
      plan = MembershipPlan.create!(
        name: "Repair six #{SecureRandom.hex(4)}", cost: 200, billing_frequency: 'custom_days',
        billing_period_days: 180, plan_type: 'primary', manual: true, visible: false, user: user
      )
      CashPayment.create!(
        user: user, membership_plan: plan, amount: 200, paid_on: Date.new(2026, 7, 1), recorded_by: users(:one)
      )
      user.update_columns(
        membership_state: 'inactive_member', membership_status: 'inactive', dues_status: 'lapsed', active: false,
        dues_due_at: Time.zone.local(2026, 8, 1), last_payment_date: Date.new(2026, 7, 1),
        membership_state_entered_at: Time.zone.local(2026, 8, 6)
      )
      user
    end

    def paypal_payment(user)
      user.paypal_payments.create!(
        paypal_id: "PP-#{SecureRandom.hex(4)}", transaction_time: 2.months.ago, amount: 50,
        currency: 'USD', status: 'Completed'
      )
    end

    def create_user(attrs = {})
      User.create!({
        authentik_id: "dues-repair-#{SecureRandom.hex(4)}",
        full_name: 'Dues Repair',
        payment_type: 'paypal'
      }.merge(attrs))
    end
  end
end
