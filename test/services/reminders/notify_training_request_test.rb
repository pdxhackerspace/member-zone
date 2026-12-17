require 'test_helper'

module Reminders
  class NotifyTrainingRequestTest < ActiveSupport::TestCase
    setup do
      ActionMailer::Base.deliveries.clear
      @now = Time.zone.local(2026, 8, 10, 8, 0, 0)
      travel_to @now
      set_reminder_cadence('training_request', enabled: true, start_offset_days: 5, interval_days: 5,
                                               max_reminders: nil)
      EmailTemplate.where(key: 'training_request_reminder').delete_all
      EmailTemplate.create!(
        key: 'training_request_reminder',
        name: 'Training Request Reminder',
        subject: '{{organization_name}}: Training request still waiting - {{training_topic}}',
        body_html: '<p>{{training_topic}} from {{requester_name}} waiting {{request_age_days}} days</p>' \
                   '<p>{{training_request_url}}</p>',
        body_text: '{{training_topic}} from {{requester_name}} waiting {{request_age_days}} days ' \
                   '{{training_request_url}}',
        enabled: true,
        send_immediately: true
      )
      @topic = TrainingTopic.create!(name: 'Reminder Mill', offered_to_members: true)
      @trainer = make_member(email: 'mill-trainer@example.com', name: 'Mill Trainer')
      @other = make_member(email: 'mill-other@example.com', name: 'Other Trainer')
      TrainerCapability.create!(user: @trainer, training_topic: @topic)
      TrainerCapability.create!(user: @other, training_topic: @topic)
    end

    test 'emails every active trainer and records the request once' do
      request = open_request

      assert_difference -> { ActionMailer::Base.deliveries.size }, 2 do
        NotifyTrainingRequest.call(now: @now)
      end

      delivery = ReminderDelivery.state_for('training_request', request)
      assert_equal @now, delivery.last_sent_at
      assert_equal 1, delivery.sent_count
      assert_equal [@trainer.email, @other.email].sort, ActionMailer::Base.deliveries.map { |mail| mail.to.first }.sort
    end

    test 'says how long the request has been waiting and links to it' do
      request = open_request

      NotifyTrainingRequest.call(now: @now)

      body = ActionMailer::Base.deliveries.last.to_s
      assert_match 'Reminder Mill', body
      assert_match 'Needs Mill', body
      assert_match 'waiting 6 days', body
      assert_match "training_requests/#{request.id}/edit", body
    end

    test 'skips a trainer who opted out and still reminds the others' do
      open_request
      NotificationOptOut.opt_out!(@other, category: 'training_request_reminder')

      assert_difference -> { ActionMailer::Base.deliveries.size }, 1 do
        NotifyTrainingRequest.call(now: @now)
      end

      recipients = ActionMailer::Base.deliveries.map { |mail| mail.to.first }
      assert_equal [@trainer.email], recipients
    end

    test 'sends nothing while the reminder is disabled' do
      ReminderSetting.find_by!(key: 'training_request').update!(enabled: false)
      open_request

      assert_no_difference -> { ActionMailer::Base.deliveries.size } do
        NotifyTrainingRequest.call(now: @now)
      end
    end

    test 'does not record a send until held mail actually goes out' do
      EmailTemplate.find_by!(key: 'training_request_reminder').update!(send_immediately: false)
      request = open_request

      assert_difference 'QueuedMail.count', 2 do
        assert_no_difference -> { ActionMailer::Base.deliveries.size } do
          NotifyTrainingRequest.call(now: @now)
        end
      end
      assert_nil ReminderDelivery.state_for('training_request', request)

      mail = QueuedMail.where(recipient: @trainer).order(:id).last
      mail.update!(status: 'approved')
      mail.deliver_now!

      delivery = ReminderDelivery.state_for('training_request', request)
      assert_equal 1, delivery.sent_count

      other = QueuedMail.where(recipient: @other).order(:id).last
      other.update!(status: 'approved')
      other.deliver_now!

      assert_equal 1, delivery.reload.sent_count
      assert_equal request, Reminders::Registry.subject_for(
        'training_request', recipient: @trainer, mailer_args: mail.mailer_args
      )
    end

    test 'rejects a held reminder when the request is closed' do
      EmailTemplate.find_by!(key: 'training_request_reminder').update!(send_immediately: false)
      request = open_request
      NotifyTrainingRequest.call(now: @now)
      mail = QueuedMail.where(recipient: @trainer).order(:id).last
      mail.update!(status: 'approved')

      request.dismiss_for_trainers!

      assert_predicate mail.reload, :rejected?
      assert_no_difference -> { ActionMailer::Base.deliveries.size } do
        mail.deliver_now!
      end
      assert_nil ReminderDelivery.state_for('training_request', request)
    end

    test 'rejects a held reminder when the request is deleted' do
      request = open_request
      mail = held_copy(request, at: @now)
      mail.update!(status: 'pending')

      request.destroy!

      assert_predicate mail.reload, :rejected?
      assert_no_difference -> { ActionMailer::Base.deliveries.size } do
        mail.deliver_now!
      end
    end

    test 'rejects a held reminder when the topic is deleted' do
      request = open_request
      mail = held_copy(request, at: @now)

      @topic.destroy!

      assert_not TrainingRequest.exists?(request.id)
      assert_predicate mail.reload, :rejected?
    end

    test 'does not queue another copy while one is still unsent' do
      EmailTemplate.find_by!(key: 'training_request_reminder').update!(send_immediately: false)
      open_request
      NotifyTrainingRequest.call(now: @now)

      assert_no_difference 'QueuedMail.count' do
        NotifyTrainingRequest.call(now: @now + 1.day)
      end
    end

    test 'a retry queued before the immediate stamp is the same reminder' do
      request = open_request
      mail = held_copy(request, at: @now)
      TrainingRequestEligibility.record_delivery!(request, at: @now + 1.second)

      mail.deliver_now!

      assert_equal 1, ReminderDelivery.state_for('training_request', request).sent_count
    end

    test 'a reminder queued after the last send counts even if the interval is lengthened' do
      request = open_request
      TrainingRequestEligibility.record_delivery!(request, at: @now - 5.days)
      ReminderSetting.find_by!(key: 'training_request').update!(interval_days: 30)

      held_copy(request, at: @now).deliver_now!

      assert_equal 2, ReminderDelivery.state_for('training_request', request).sent_count
    end

    test 'rebuilds a queued reminder when the template is disabled' do
      EmailTemplate.find_by!(key: 'training_request_reminder').update!(enabled: false)
      open_request
      NotifyTrainingRequest.call(now: @now)
      mail = QueuedMail.find_by!(recipient: @trainer, mailer_action: 'training_request_reminder')

      mail.regenerate!

      assert_includes mail.reload.body_text, 'Reminder Mill'
    end

    test 'leaves a request alone once the training is recorded' do
      request = open_request
      request.update!(status: 'responded', responded_at: @now)

      assert_no_difference -> { ActionMailer::Base.deliveries.size } do
        NotifyTrainingRequest.call(now: @now)
      end
    end

    private

    def held_copy(request, at:)
      mail = QueuedMail.create!(
        to: @trainer.email, subject: 'Still waiting', body_html: '<p>Waiting</p>', body_text: 'Waiting',
        reason: 'Training request still waiting', mailer_action: 'training_request_reminder',
        status: 'approved', recipient: @trainer, mailer_args: { 'training_request_id' => request.id }
      )
      mail.update_columns(created_at: at)
      mail
    end

    def open_request
      requester = make_member(email: 'needs-mill@example.com', name: 'Needs Mill')
      request = TrainingRequest.create!(
        user: requester,
        training_topic: @topic,
        status: 'pending',
        share_contact_info: true
      )
      request.update_columns(created_at: @now - 6.days)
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
