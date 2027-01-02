require 'test_helper'

class MembershipPlanTest < ActiveSupport::TestCase
  test 'shared plan scope excludes personal plans' do
    shared = MembershipPlan.shared
    assert(shared.all? { |p| p.user_id.nil? })
  end

  test 'personal plan scope excludes shared plans' do
    personal = MembershipPlan.personal
    assert(personal.all? { |p| p.user_id.present? })
  end

  test 'personal? returns true for plans with user_id' do
    plan = membership_plans(:personal_equipment_donation)
    assert plan.personal?
  end

  test 'personal? returns false for shared plans' do
    plan = membership_plans(:monthly_standard)
    assert_not plan.personal?
  end

  test 'personal plan enforces manual true' do
    user = users(:cash_payer)
    plan = MembershipPlan.new(
      name: 'Test Personal', cost: 50, billing_period_days: 30,
      plan_type: 'primary', user: user, manual: false, visible: true, display_order: 1
    )
    plan.valid?
    assert plan.manual?, 'personal plan should enforce manual: true'
    assert_not plan.visible?, 'personal plan should enforce visible: false'
  end

  test 'personal plan enforces visible false' do
    user = users(:cash_payer)
    plan = MembershipPlan.new(
      name: 'Test Personal Visible', cost: 50, billing_period_days: 30,
      plan_type: 'primary', user: user, visible: true, display_order: 1
    )
    plan.valid?
    assert_not plan.visible?
  end

  test 'shared plan name uniqueness is enforced' do
    existing = membership_plans(:monthly_standard)
    plan = MembershipPlan.new(
      name: existing.name, cost: 99, billing_frequency: 'monthly',
      plan_type: 'primary', display_order: 1
    )
    assert_not plan.valid?
    assert plan.errors.key?(:name)
  end

  test 'personal plans can share names with shared plans' do
    user = users(:cash_payer)
    existing = membership_plans(:monthly_standard)
    plan = MembershipPlan.new(
      name: existing.name, cost: 99, billing_period_days: 30,
      plan_type: 'primary', user: user, display_order: 1
    )
    assert plan.valid?, plan.errors.full_messages.join(', ')
  end

  test 'personal plans can share names with other personal plans' do
    user = users(:one)
    plan = MembershipPlan.new(
      name: 'Equipment Donation', cost: 50, billing_period_days: 30,
      plan_type: 'primary', user: user, display_order: 1
    )
    assert plan.valid?, plan.errors.full_messages.join(', ')
  end

  test 'display_name includes user name for personal plans' do
    plan = membership_plans(:personal_equipment_donation)
    assert_includes plan.display_name, plan.user.display_name
    assert_includes plan.display_name, plan.name
  end

  test 'display_name for shared plans does not include user name' do
    plan = membership_plans(:monthly_standard)
    assert_includes plan.display_name, plan.name
    assert_includes plan.display_name, format('%.2f', plan.cost)
  end

  test 'personal plan requires billing period days' do
    plan = MembershipPlan.new(
      name: 'Missing Days',
      cost: 50,
      plan_type: 'primary',
      user: users(:cash_payer)
    )

    assert_not plan.valid?
    assert_includes plan.errors[:billing_period_days], "can't be blank"
  end

  test 'personal plan billing cycle uses configured days' do
    plan = membership_plans(:personal_equipment_donation)

    assert_equal 30.days, plan.billing_cycle_duration
    assert_equal '30 days', plan.billing_label
  end

  test 'shared plan with cash payments cannot be destroyed' do
    plan = create_shared_manual_plan
    payment = create_cash_payment(plan)
    CashPayments::Recorder.sync_payment_event!(payment)

    assert_not plan.destroy
    assert plan.errors[:base].any?
    assert MembershipPlan.exists?(plan.id)
    assert CashPayment.exists?(payment.id)
    assert payment.payment_events.exists?(event_type: 'payment')
  end

  test 'shared plan without cash payments can be destroyed' do
    assert create_shared_manual_plan.destroy
  end

  test 'personal plan with cash payments cannot be destroyed' do
    plan = membership_plans(:personal_equipment_donation)

    assert_no_difference(['MembershipPlan.count', 'CashPayment.count']) { assert_not plan.destroy }
  end

  test 'personal plan without cash payments can be destroyed' do
    plan = membership_plans(:personal_equipment_donation)
    plan.cash_payments.destroy_all

    assert plan.reload.destroy
  end

  test 'deleting a member removes their personal plan and their own cash payments' do
    user = users(:cash_payer)
    plan = membership_plans(:personal_equipment_donation)
    payment = cash_payments(:sample_cash_payment)

    user.destroy!

    assert_not MembershipPlan.exists?(plan.id)
    assert_not CashPayment.exists?(payment.id)
  end

  test 'deleting a member cannot erase another member\'s cash payment' do
    user = users(:cash_payer)
    plan = membership_plans(:personal_equipment_donation)
    other_payment = create_cash_payment(plan, user: users(:one))

    assert_raises(ActiveRecord::RecordNotDestroyed) { user.destroy! }

    assert User.exists?(user.id)
    assert CashPayment.exists?(other_payment.id)
    assert CashPayment.exists?(cash_payments(:sample_cash_payment).id)
  end

  private

  def create_shared_manual_plan
    MembershipPlan.create!(name: 'Shared Manual', cost: 40, billing_frequency: 'monthly',
                           plan_type: 'primary', manual: true, display_order: 1)
  end

  def create_cash_payment(plan, user: users(:cash_payer))
    CashPayment.create!(user: user, membership_plan: plan, amount: 40, paid_on: Date.current)
  end
end
