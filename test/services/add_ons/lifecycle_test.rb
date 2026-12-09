require 'test_helper'

module AddOns
  class LifecycleTest < ActiveSupport::TestCase
    setup do
      @member = users(:two)
      @staff = users(:one)
      @staff.update_columns(is_admin: true)
      @plan = membership_plans(:supplementary_storage)
    end

    test 'approve activates a pending request, stamps the approver, and attaches the plan' do
      other = MembershipPlan.create!(name: 'Bin rental', cost: 10, billing_frequency: 'monthly',
                                     plan_type: 'supplementary', display_order: 2)
      add_ons(:storage_bin).membership_plans << other
      holding = user_add_ons(:bin_pending)
      holding.update!(membership_plan: other)

      assert_difference -> { QueuedMail.where(mailer_action: 'add_on_approved').count }, 1 do
        Approve.call(holding, by: @staff)
      end

      holding.reload
      assert_predicate holding, :active?
      assert_equal @staff, holding.approved_by
      assert_equal Date.current, holding.started_on
      assert @member.supplementary_plans.exists?(other.id)
    end

    test 'decline closes a pending request and emails the member' do
      holding = user_add_ons(:bin_pending)

      assert_difference -> { QueuedMail.where(mailer_action: 'add_on_declined').count }, 1 do
        Decline.call(holding, by: @staff)
      end

      assert_predicate holding.reload, :declined?
      assert_equal @staff, holding.approved_by
      assert_not @member.supplementary_plans.exists?(@plan.id)
    end

    test 'approve and decline refuse a holding that is not pending' do
      holding = user_add_ons(:locker_active)

      assert_not Approve.call(holding, by: @staff).errors.empty?
      assert_not Decline.call(holding, by: @staff).errors.empty?
      assert_predicate holding.reload, :active?
    end

    test 'release ends an active holding and drops the plan when it was the last one' do
      holding = user_add_ons(:shelf_active)
      SupplementaryPlans.attach!(holding)
      assert users(:one).supplementary_plans.exists?(@plan.id)

      Release.call(holding)

      assert_predicate holding.reload, :ended?
      assert_equal Date.current, holding.ended_on
      assert_not users(:one).supplementary_plans.exists?(@plan.id)
    end

    test 'the plan stays while another active add-on still uses it' do
      member = users(:one)
      extra = UserAddOn.create!(user: member, add_on: add_ons(:shelf), membership_plan: @plan, status: 'active',
                                started_on: Date.current)
      SupplementaryPlans.attach!(extra)

      Release.call(user_add_ons(:shelf_active))

      assert member.supplementary_plans.exists?(@plan.id)

      Release.call(extra)

      assert_not member.supplementary_plans.exists?(@plan.id)
    end

    test 'releasing a pending request does not touch plans' do
      holding = user_add_ons(:bin_pending)

      assert_no_difference -> { UserSupplementaryPlan.count } do
        Release.call(holding)
      end

      assert_predicate holding.reload, :ended?
    end

    test 'changing the plan on an active holding moves the projection' do
      other = MembershipPlan.create!(name: 'Shelf plus', cost: 15, billing_frequency: 'monthly',
                                     plan_type: 'supplementary', display_order: 3)
      add_ons(:shelf).membership_plans << other
      holding = user_add_ons(:shelf_active)
      SupplementaryPlans.attach!(holding)

      Update.call(holding, { membership_plan_id: other.id })

      assert_equal other, holding.reload.membership_plan
      assert users(:one).supplementary_plans.exists?(other.id)
      assert_not users(:one).supplementary_plans.exists?(@plan.id)
    end

    test 'a range of units is created and an existing label is reactivated' do
      add_on = add_ons(:cabinet)
      add_on_units(:cabinet_retired).update!(active: false)

      assert UnitRange.call(add_on, '3-5')
      assert_equal %w[3 4 5], add_on.add_on_units.where(label: %w[3 4 5]).order(:label).pluck(:label)

      assert UnitRange.call(add_on, '9')
      assert_predicate add_on_units(:cabinet_retired).reload, :active?
    end

    test 'adding a unit label matches an existing one regardless of case' do
      add_on = add_ons(:cabinet)
      AddOnUnit.create!(add_on: add_on, label: 'A-1', active: false)

      assert UnitRange.call(add_on, 'a-1')

      unit = add_on.add_on_units.where('LOWER(label) = ?', 'a-1').sole
      assert_equal 'A-1', unit.label
      assert_predicate unit, :active?
    end

    test 'a backwards range is refused' do
      assert_not UnitRange.call(add_ons(:cabinet), '8-1')
      assert_includes add_ons(:cabinet).errors.full_messages, 'That range is empty.'
    end
  end
end
