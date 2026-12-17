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

    test 'removing the last complimentary group turns that holding off' do
      @group.users << @member
      add_on = add_ons(:locker)
      previous = add_on.complimentary_group_ids
      add_on.update!(complimentary_group_ids: [])

      assert_difference -> { QueuedMail.where(mailer_action: 'add_on_changed', recipient: @member).count }, 1 do
        ComplimentarySync.add_on(add_on, previous_group_ids: previous)
      end

      assert_not @holding.reload.complimentary?
    end

    test 'saving complimentary groups leaves a staff grant for someone outside them' do
      holding = user_add_ons(:shelf_active)
      holding.update!(complimentary: true, membership_plan: nil)
      add_on = add_ons(:shelf)
      add_on.update!(complimentary_group_ids: [@group.id])

      ComplimentarySync.add_on(add_on, previous_group_ids: [])

      assert_predicate holding.reload, :complimentary?
    end

    test 'joining a group releases the supplementary plan' do
      holding = user_add_ons(:shelf_active)
      plan = holding.membership_plan
      UserSupplementaryPlan.create!(user: @member, membership_plan: plan)
      add_ons(:shelf).complimentary_groups << @group

      @group.users << @member

      assert_not @member.supplementary_plans.exists?(plan.id)
      assert_nil holding.reload.membership_plan
    end

    test 'a group that copies another still comps the holding' do
      copy = @group.application.application_groups.create!(
        name: 'Copy of sample', authentik_name: 'sample:copy', member_source: 'sync_group', sync_with_group: @group
      )
      nested = @group.application.application_groups.create!(
        name: 'Copy of the copy', authentik_name: 'sample:copy:nested', member_source: 'sync_group',
        sync_with_group: copy
      )
      add_ons(:locker).update!(complimentary_group_ids: [nested.id])

      @group.users << @member

      assert_predicate @holding.reload, :complimentary?
    end

    test 'deleting a complimentary group turns the holding off' do
      @group.users << @member

      @group.destroy!

      assert_not @holding.reload.complimentary?
    end

    test 'changing who a group includes updates complimentary holdings' do
      @group.users << @member
      assert_predicate @holding.reload, :complimentary?

      @group.update!(member_source: 'admin_members')

      assert_not @holding.reload.complimentary?
    end

    test 'changing who a group includes leaves a staff grant for someone it does not cover' do
      holding = user_add_ons(:shelf_active)
      holding.update!(complimentary: true, membership_plan: nil)
      add_ons(:shelf).complimentary_groups << @group

      @group.update!(member_source: 'admin_members')

      assert_predicate holding.reload, :complimentary?
    end

    test 'removing a paused training leaves a staff grant' do
      holding = user_add_ons(:shelf_active)
      holding.update!(complimentary: true, membership_plan: nil)
      group = trained_in_group
      add_ons(:shelf).complimentary_groups << group
      training = Training.create!(
        trainee: @member, training_topic: group.training_topic, trained_at: 1.day.ago,
        paused_at: Time.current, paused_reason: 'Safety review'
      )

      training.destroy!

      assert_predicate holding.reload, :complimentary?
    end

    test 'losing the training that covered a holding turns complimentary off' do
      group = trained_in_group
      add_ons(:locker).update!(complimentary_group_ids: [group.id])
      training = Training.create!(trainee: @member, training_topic: group.training_topic, trained_at: 1.day.ago)
      assert_predicate @holding.reload, :complimentary?

      training.destroy!

      assert_not @holding.reload.complimentary?
    end

    test 'a manual complimentary holding is left alone when the add-on has no group' do
      holding = user_add_ons(:shelf_active)
      holding.update!(complimentary: true, membership_plan: nil)

      @group.users << @member

      assert_predicate holding.reload, :complimentary?
    end

    def trained_in_group
      @group.application.application_groups.create!(
        name: 'Trained on laser', authentik_name: 'sample:laser', member_source: 'trained_in',
        training_topic: training_topics(:laser_cutting)
      )
    end
  end
end
