require 'test_helper'

module AddOns
  class RequestTest < ActiveSupport::TestCase
    setup do
      @member = users(:two)
      @staff = users(:one)
      @staff.update_columns(is_admin: true)
    end

    test 'an immediate add-on starts active and a free one attaches no plan' do
      assert_no_difference -> { UserSupplementaryPlan.count } do
        assert_difference -> { QueuedMail.where(mailer_action: 'add_on_added', recipient: @member).count }, 1 do
          holding = Request.call(user: @member, add_on: add_ons(:locker), by: @member, identifier: 'C-4')

          assert_predicate holding, :persisted?
          assert_predicate holding, :active?
          assert_equal Date.current, holding.started_on
          assert_nil holding.approved_by
        end
      end
    end

    test 'a member request that needs approval stays pending and emails staff' do
      assert_difference -> { QueuedMail.where(mailer_action: 'add_on_requested').count }, 1 do
        holding = Request.call(user: @member, add_on: add_ons(:storage_bin), by: @member, identifier: '22')

        assert_predicate holding, :pending?
        assert_nil holding.started_on
      end

      mail = QueuedMail.where(mailer_action: 'add_on_requested').order(:id).last
      assert_equal @staff, mail.recipient
      assert_includes mail.body_text, 'Storage bin'
      assert_equal 0, QueuedMail.where(mailer_action: 'add_on_added').count
    end

    test 'staff assignment starts active even when the add-on needs approval' do
      holding = Request.call(user: @member, add_on: add_ons(:storage_bin), by: @staff, identifier: '30',
                             notes: 'Near the door')

      assert_predicate holding, :active?
      assert_equal @staff, holding.approved_by
      assert_equal 'Near the door', holding.notes
      assert_equal 0, QueuedMail.where(mailer_action: 'add_on_approved').count
    end

    test 'a privilege holder assigns active the same way an administrator does' do
      @staff.update_columns(is_admin: false)
      grant_privileges(@staff, 'add_ons.assign')

      holding = Request.call(user: @member, add_on: add_ons(:storage_bin), by: @staff, identifier: '31')

      assert_predicate holding, :active?
    end

    test 'a priced add-on requires one of its plans and attaches it when active' do
      missing = Request.call(user: @member, add_on: add_ons(:shelf), by: @member)

      assert_not missing.persisted?
      assert_includes missing.errors[:membership_plan], 'must be chosen'

      holding = Request.call(user: @member, add_on: add_ons(:shelf), by: @member,
                             plan: membership_plans(:supplementary_storage))

      assert_predicate holding, :active?
      assert @member.supplementary_plans.exists?(membership_plans(:supplementary_storage).id)
    end

    test 'staff can assign a priced add-on as complimentary without attaching a plan' do
      assert_no_difference -> { UserSupplementaryPlan.count } do
        holding = Request.call(user: @member, add_on: add_ons(:shelf), by: @staff, complimentary: true,
                               plan: membership_plans(:supplementary_storage))

        assert_predicate holding, :persisted?
        assert_predicate holding, :complimentary?
        assert_nil holding.membership_plan
        assert_predicate holding, :payment_not_tracked?
      end
    end

    test 'a member in a complimentary group gets the add-on free' do
      group = application_groups(:sample_group)
      add_ons(:shelf).complimentary_groups << group
      group.users << @member

      holding = Request.call(user: @member, add_on: add_ons(:shelf), by: @member,
                             plan: membership_plans(:supplementary_storage))

      assert_predicate holding, :persisted?
      assert_predicate holding, :complimentary?
      assert_nil holding.membership_plan
    end

    test 'a member cannot make a priced add-on complimentary' do
      holding = Request.call(user: @member, add_on: add_ons(:shelf), by: @member, complimentary: true)

      assert_not holding.persisted?
      assert_includes holding.errors[:membership_plan], 'must be chosen'
    end

    test 'inventory takes a free unit' do
      holding = Request.call(user: users(:one), add_on: add_ons(:cabinet), by: @staff, unit: add_on_units(:cabinet_two))

      assert_predicate holding, :active?
      assert_equal '2', holding.display_identifier
      assert_nil holding.identifier
    end

    test 'a taken identifier is reported instead of raising' do
      holding = Request.call(user: @member, add_on: add_ons(:locker), by: @member, identifier: 'B-12')

      assert_not holding.persisted?
      assert_includes holding.errors.full_messages.join, 'already'
    end
  end
end
