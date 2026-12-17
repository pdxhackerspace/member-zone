require 'test_helper'

class TrainingRequestReminderJobTest < ActiveJob::TestCase
  setup do
    ReminderSetting.seed_defaults!
  end

  test 'perform completes when the reminder is disabled' do
    assert_not ReminderSetting.find_by!(key: 'training_request').enabled?

    assert_nil TrainingRequestReminderJob.perform_now
  end

  test 'perform sends when the reminder is enabled and a request is due' do
    now = Time.zone.local(2026, 8, 10, 8, 0, 0)
    set_reminder_cadence('training_request', enabled: true, start_offset_days: 5, interval_days: 5)
    EmailTemplate.where(key: 'training_request_reminder').delete_all
    EmailTemplate.create!(
      key: 'training_request_reminder',
      name: 'Training Request Reminder',
      subject: 'Still waiting',
      body_html: '<p>Hi</p>',
      body_text: 'Hi',
      enabled: true,
      send_immediately: true
    )
    topic = TrainingTopic.create!(name: 'Job Lathe', offered_to_members: true)
    trainer = User.create!(
      email: 'job-trainer@example.com',
      full_name: 'Job Trainer',
      username: 'jobtrainer',
      membership_state: 'current_member'
    )
    requester = User.create!(
      email: 'job-requester@example.com',
      full_name: 'Job Requester',
      username: 'jobrequester',
      membership_state: 'current_member'
    )
    TrainerCapability.create!(user: trainer, training_topic: topic)
    request = TrainingRequest.create!(user: requester, training_topic: topic, status: 'pending',
                                       share_contact_info: false)
    request.update_columns(created_at: now - 6.days)
    request.reload

    travel_to now do
      assert_difference -> { ActionMailer::Base.deliveries.size }, 1 do
        TrainingRequestReminderJob.perform_now
      end
    end
  end
end
