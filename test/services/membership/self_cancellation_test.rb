require 'test_helper'

module Membership
  class SelfCancellationTest < ActiveSupport::TestCase
    test 'a covered member is recorded as cancelled and keeps the paid-through date' do
      user = member(state: 'current_member', dues_due_at: 20.days.from_now)

      result = SelfCancellation.call(user, source: 'profile')

      assert_predicate result, :applied?
      assert_equal 'cancelled_member', user.reload.membership_state
      assert_predicate user, :cancellation_recorded?
      assert Journal.exists?(user: user, action: 'membership_self_cancelled')
    end

    test 'an overdue member loses access because the paid-through date has passed' do
      user = member(state: 'overdue_member', dues_due_at: 10.days.ago)

      result = SelfCancellation.call(user, source: 'email_link')

      assert_predicate result, :applied?
      assert_equal 'inactive_member', user.reload.membership_state
      assert_predicate user, :cancellation_recorded?
    end

    test 'a member already lapsed to inactive gets the cancellation recorded' do
      user = member(state: 'inactive_member', dues_due_at: 2.months.ago)

      result = SelfCancellation.call(user, source: 'email_link')

      assert_equal :noted, result.status
      assert_equal 'inactive_member', user.reload.membership_state
      assert_predicate user, :cancellation_recorded?
    end

    test 'a second confirmation does not write another journal entry' do
      user = member(state: 'current_member', dues_due_at: 20.days.from_now)
      SelfCancellation.call(user, source: 'profile')

      result = SelfCancellation.call(user.reload, source: 'profile')

      assert_predicate result, :already_recorded?
      assert_equal 1, Journal.where(user: user, action: 'membership_self_cancelled').count
    end

    test 'a retry after cancellation still withdraws queued past-due reminders' do
      user = member(state: 'current_member', dues_due_at: 20.days.from_now)
      mail = QueuedMail.create!(
        to: user.email, subject: 'Your dues are past due', body_html: '<p>Hi</p>', body_text: 'Hi',
        reason: 'Dues overdue', mailer_action: 'payment_past_due', recipient: user, status: 'pending'
      )
      SelfCancellation.call(user, source: 'profile')
      mail.update_column(:status, 'pending')

      SelfCancellation.call(user.reload, source: 'profile')

      assert_equal 'rejected', mail.reload.status
    end

    test 'overdue self-cancellation does not queue sorry-to-see-you-go mail' do
      user = member(state: 'overdue_member', dues_due_at: 10.days.ago)

      assert_no_difference -> { QueuedMail.where(mailer_action: 'membership_cancelled', recipient: user).count } do
        SelfCancellation.call(user, source: 'email_link')
      end
    end

    test 'a banned member cannot cancel themselves' do
      user = member(state: 'banned_member', dues_due_at: 20.days.from_now)

      result = SelfCancellation.call(user, source: 'profile')

      assert_predicate result, :ineligible?
      assert_equal 'banned_member', user.reload.membership_state
      assert_not_predicate user, :cancellation_recorded?
    end

    test 'queued past-due reminders are withdrawn' do
      user = member(state: 'current_member', dues_due_at: 20.days.from_now)
      mail = QueuedMail.create!(
        to: user.email, subject: 'Your dues are past due', body_html: '<p>Hi</p>', body_text: 'Hi',
        reason: 'Dues overdue', mailer_action: 'payment_past_due', recipient: user, status: 'pending'
      )

      SelfCancellation.call(user, source: 'email_link')

      assert_equal 'rejected', mail.reload.status
    end

    test 'a current member whose dues date has passed lands inactive' do
      user = member(state: 'current_member', dues_due_at: 2.days.ago)

      SelfCancellation.call(user, source: 'profile')

      assert_equal 'inactive_member', user.reload.membership_state
    end

    private

    def member(state:, dues_due_at:)
      User.create!(
        authentik_id: "self-cancel-#{SecureRandom.hex(4)}",
        full_name: 'Self Cancelling Member',
        email: "self-cancel-#{SecureRandom.hex(4)}@example.com",
        payment_type: 'recharge',
        membership_state: state,
        dues_due_at: dues_due_at
      )
    end
  end
end
