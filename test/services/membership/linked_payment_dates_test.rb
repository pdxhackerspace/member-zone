require 'test_helper'

module Membership
  class LinkedPaymentDatesTest < ActiveSupport::TestCase
    test 'a cash-only member gets a due date from the cash payment plan' do
      user = create_user
      user.update_columns(membership_start_date: nil)
      plan = cash_plan(user, 180)
      paid_on = Date.new(2026, 7, 1)
      CashPayment.create!(
        user: user, membership_plan: plan, amount: 200, paid_on: paid_on, recorded_by: users(:one)
      )

      updates = LinkedPaymentDates.new(user.reload).updates

      assert_equal Date.new(2026, 12, 28), updates[:dues_due_at].to_date
      assert_equal(paid_on + 1.month, updates[:membership_start_date])
    end

    test 'cash coverage is not replaced by an earlier member-plan cycle' do
      user = create_user(membership_plan: membership_plans(:monthly_standard), dues_due_at: Date.new(2026, 8, 1))
      user.paypal_payments.create!(
        paypal_id: "PP-#{SecureRandom.hex(4)}", transaction_time: Time.zone.local(2026, 7, 1, 12),
        amount: 50, currency: 'USD', status: 'Completed'
      )
      CashPayment.create!(
        user: user, membership_plan: cash_plan(user, 180), amount: 200,
        paid_on: Date.new(2026, 7, 1), recorded_by: users(:one)
      )

      updates = LinkedPaymentDates.new(user.reload).updates

      assert_equal Date.new(2026, 12, 28), updates[:dues_due_at].to_date
    end

    test 'a due date already further out is left alone' do
      user = create_user(membership_start_date: Date.new(2026, 1, 1), dues_due_at: Date.new(2027, 6, 1))
      CashPayment.create!(
        user: user, membership_plan: cash_plan(user, 30), amount: 40,
        paid_on: Date.new(2026, 12, 1), recorded_by: users(:one)
      )

      assert_empty LinkedPaymentDates.new(user).updates
    end

    private

    def cash_plan(user, days)
      MembershipPlan.create!(
        name: "Link cash #{SecureRandom.hex(4)}", cost: 40, billing_frequency: 'custom_days',
        billing_period_days: days, plan_type: 'primary', manual: true, visible: false, user: user
      )
    end

    def create_user(attrs = {})
      User.create!({
        authentik_id: "link-dates-#{SecureRandom.hex(4)}",
        full_name: 'Link Dates',
        payment_type: 'cash',
        membership_state: 'current_member'
      }.merge(attrs))
    end
  end
end
