require 'test_helper'

module AddOns
  class ComplimentarySyncTest < ActiveSupport::TestCase
    setup do
      @member = users(:one)
      @holding = user_add_ons(:locker_active)
      @group = application_groups(:sample_group)
      add_ons(:locker).complimentary_groups << @group
    end

    test 'joining a group comps an add-on the member already holds and emails them' do
      assert_difference -> { QueuedMail.where(mailer_action: 'add_on_changed', recipient: @member).count }, 1 do
        @group.users << @member
      end

      assert_predicate @holding.reload, :complimentary?
      assert_includes QueuedMail.where(recipient: @member).order(:id).last.body_text, 'Complimentary'
    end

    test 'leaving the last group turns complimentary off and emails them' do
      @group.users << @member
      assert_predicate @holding.reload, :complimentary?

      assert_difference -> { QueuedMail.where(mailer_action: 'add_on_changed', recipient: @member).count }, 1 do
        @group.users.delete(@member)
      end

      assert_not @holding.reload.complimentary?
    end

    test 'a priced holding can lose complimentary without a replacement plan' do
      holding = user_add_ons(:shelf_active)
      add_ons(:shelf).complimentary_groups << @group
      @group.users << @member
      assert_predicate holding.reload, :complimentary?
      assert_nil holding.membership_plan

      @group.users.delete(@member)

      assert_not holding.reload.complimentary?
    end

    test 'joining a group does not assign an add-on' do
      member = users(:two)

      assert_no_difference -> { member.user_add_ons.count } do
        @group.users << member
      end
    end

    test 'a manual complimentary holding is left alone when the add-on has no group' do
      holding = user_add_ons(:shelf_active)
      holding.update!(complimentary: true, membership_plan: nil)

      @group.users << @member

      assert_predicate holding.reload, :complimentary?
    end
  end
end
