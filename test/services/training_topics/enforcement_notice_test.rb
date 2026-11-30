require 'test_helper'

module TrainingTopics
  class EnforcementNoticeTest < ActiveSupport::TestCase
    setup do
      EmailTemplate.seed_defaults!
      @topic = training_topics(:laser_cutting)
      @topic.update!(enforced: true)
      @trained = users(:one)
      @untrained = users(:two)
      Training.create!(trainee: @trained, training_topic: @topic, trained_at: Time.current)
    end

    test 'the trained audience reaches only active members trained in the topic' do
      recipients = EnforcementNotice.new(topic: @topic, enforced: true, audience: 'trained').recipients

      assert_includes recipients, @trained
      assert_not_includes recipients, @untrained
    end

    test 'the members audience reaches active members who are not service accounts' do
      recipients = EnforcementNotice.new(topic: @topic, enforced: true, audience: 'members').recipients

      assert_includes recipients, @trained
      assert_includes recipients, @untrained if @untrained.active? && !@untrained.service_account?
      assert(recipients.none? { |user| !user.active? || user.service_account? })
    end

    test 'queues the enforcement email with the topic and its new state' do
      EnforcementNotice.call(topic: @topic, enforced: true, audience: 'trained')

      mail = QueuedMail.find_by!(recipient: @trained, mailer_action: 'training_topic_enforcement_changed')
      assert_includes mail.subject, 'Training for Laser Cutting is now enforced'
      assert_includes mail.body_text, 'you need to be trained in it before you use it'
      assert_includes mail.body_text, "/training/#{@topic.id}"
    end

    test 'describes a topic that is no longer enforced' do
      @topic.update!(enforced: false)
      EnforcementNotice.call(topic: @topic, enforced: false, audience: 'trained')

      mail = QueuedMail.find_by!(recipient: @trained, mailer_action: 'training_topic_enforcement_changed')
      assert_includes mail.subject, 'is no longer enforced'
      assert_includes mail.body_text, 'no longer required'
    end

    test 'sends nothing when the flag has changed back since the editor asked' do
      @topic.update!(enforced: false)

      assert_no_difference -> { QueuedMail.count } do
        assert_equal 0, EnforcementNotice.call(topic: @topic, enforced: true, audience: 'members')
      end
    end

    test 'sends nothing for an unknown audience' do
      assert_no_difference -> { QueuedMail.count } do
        EnforcementNotice.call(topic: @topic, enforced: true, audience: 'everyone')
      end
    end

    test 'queued mail regenerates from the mailer when the template is disabled' do
      EmailTemplate.find_by!(key: 'training_topic_enforcement_changed').update!(enabled: false)
      EnforcementNotice.call(topic: @topic, enforced: true, audience: 'trained')

      mail = QueuedMail.find_by!(recipient: @trained, mailer_action: 'training_topic_enforcement_changed')
      assert_includes mail.subject, 'Training for Laser Cutting is now enforced'
    end
  end
end
