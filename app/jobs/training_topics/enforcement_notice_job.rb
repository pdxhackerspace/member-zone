module TrainingTopics
  # Queues the enforcement-change email for each recipient outside the request, since the audience
  # can be every active member.
  class EnforcementNoticeJob < ApplicationJob
    queue_as :default

    def perform(topic_id, enforced, audience)
      topic = TrainingTopic.find_by(id: topic_id)
      return unless topic

      EnforcementNotice.call(topic: topic, enforced: enforced, audience: audience)
    end
  end
end
