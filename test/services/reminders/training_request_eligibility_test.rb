require 'test_helper'

module Reminders
  class TrainingRequestEligibilityTest < ActiveSupport::TestCase
    setup do
      @now = Time.zone.local(2026, 8, 10, 8, 0, 0)
      travel_to @now
      set_reminder_cadence('training_request', enabled: true, start_offset_days: 5, interval_days: 5,
                                               max_reminders: nil)
      @topic = TrainingTopic.create!(name: 'Reminder Lathe', offered_to_members: true)
      @trainer = make_member(email: 'lathe-trainer@example.com', name: 'Lathe Trainer')
      TrainerCapability.create!(user: @trainer, training_topic: @topic)
    end

    test 'a request is due once it has been waiting five days' do
      request = open_request(ago: 5.days)

      assert TrainingRequestEligibility.due?(request, now: @now)
      assert_includes TrainingRequestEligibility.due(now: @now), request
      assert_equal 1, TrainingRequestEligibility.count_due(now: @now)
      assert_equal 1, TrainingRequestEligibility.total_awaiting
    end

    test 'a newer request is waiting but not yet due' do
      request = open_request(ago: 4.days)

      assert_not TrainingRequestEligibility.due?(request, now: @now)
      assert_equal 0, TrainingRequestEligibility.count_due(now: @now)
      assert_equal 1, TrainingRequestEligibility.total_awaiting
    end

    test 'recording training or dismissing the request ends the sequence' do
      recorded = open_request(ago: 10.days, email: 'recorded@example.com')
      recorded.update!(status: 'responded', responded_at: @now)
      dismissed = open_request(ago: 10.days, email: 'dismissed@example.com')
      dismissed.update!(status: 'closed')

      assert_not TrainingRequestEligibility.due?(recorded, now: @now)
      assert_not TrainingRequestEligibility.due?(dismissed, now: @now)
      assert_equal 0, TrainingRequestEligibility.total_awaiting
    end

    test 'a request is not due when every trainer opted out' do
      NotificationOptOut.opt_out!(@trainer, category: 'training_request_reminder', source: 'self_service')
      request = open_request(ago: 10.days)

      assert_not TrainingRequestEligibility.due?(request, now: @now)
      assert_equal 0, TrainingRequestEligibility.count_due(now: @now)
      assert_equal 1, TrainingRequestEligibility.total_awaiting
    end

    test 'a topic with no active trainer is left alone' do
      @trainer.update_columns(active: false)
      request = open_request(ago: 10.days)

      assert_not TrainingRequestEligibility.due?(request, now: @now)
      assert_equal 0, TrainingRequestEligibility.total_awaiting
    end

    test 'the next reminder waits five days from the last one that sent' do
      request = open_request(ago: 20.days)
      record_reminder_sent('training_request', request, at: @now - 4.days)

      assert_not TrainingRequestEligibility.due?(request, now: @now)

      ReminderDelivery.state_for('training_request', request).update!(last_sent_at: @now - 5.days)

      assert TrainingRequestEligibility.due?(request.reload, now: @now)
    end

    test 'a reminder still in the review queue is not due again' do
      request = open_request(ago: 10.days)
      QueuedMail.create!(
        to: @trainer.email,
        subject: 'Still waiting',
        body_html: '<p>Waiting</p>',
        body_text: 'Waiting',
        reason: 'Training request still waiting',
        mailer_action: 'training_request_reminder',
        status: 'pending',
        recipient: @trainer,
        mailer_args: { 'training_request_id' => request.id }
      )

      assert_not TrainingRequestEligibility.due?(request, now: @now)
      assert_empty TrainingRequestEligibility.due(now: @now)
    end

    private

    def open_request(ago:, email: 'needs-lathe@example.com')
      requester = make_member(email: email, name: 'Needs Lathe')
      request = TrainingRequest.create!(
        user: requester,
        training_topic: @topic,
        status: 'pending',
        share_contact_info: false
      )
      request.update_columns(created_at: @now - ago)
      request.reload
    end

    def make_member(email:, name:)
      User.create!(
        email: email,
        full_name: name,
        username: email.split('@').first,
        membership_state: 'current_member'
      )
    end
  end
end
