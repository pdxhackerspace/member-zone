# One message to the active trainers of a topic, sent by anyone who may see the topic.
# Trainers are already named on every topic page, so unlike TrainingTopicContact there
# is no opt-in setting. Each trainer gets their own Message, so replies come straight back.
class TrainingTopicTrainersContact
  Result = TrainingTopicContact::Result

  def initialize(topic:, sender:, subject:, body:)
    @topic = topic
    @sender = sender
    @subject = subject.to_s.strip
    @body = body.to_s.strip
  end

  # Active trainers for a set of topics, grouped by topic id, for naming them in the catalog.
  def self.active_trainers_by_topic(topic_ids)
    return {} if topic_ids.empty?

    TrainerCapability.joins(:user).merge(User.active)
                     .where(training_topic_id: topic_ids)
                     .includes(:user)
                     .order(User.arel_table[:full_name].asc, User.arel_table[:id].asc)
                     .group_by(&:training_topic_id)
                     .transform_values { |capabilities| capabilities.map(&:user).uniq }
  end

  def deliver
    error = refusal
    return failure(error) if error

    sent = recipients.count { |recipient| deliver_one(recipient).persisted? }
    return failure('The message could not be sent.') if sent.zero?

    Result.new(sent_count: sent, error: nil)
  end

  private

  def refusal
    return 'A subject and a message are both required.' if @subject.blank? || @body.blank?
    if @subject.length > TrainingTopicContact::MAX_SUBJECT || @body.length > TrainingTopicContact::MAX_BODY
      return 'That message is too long.'
    end
    return 'This topic has no trainers to contact.' if recipients.empty?

    nil
  end

  def recipients
    @recipients ||= @topic.trainers.merge(User.active).where.not(id: @sender&.id).distinct.order(:full_name, :id).to_a
  end

  def deliver_one(recipient)
    DirectMessage.deliver(sender: @sender, recipient: recipient, subject: @subject, body: @body)
  end

  def failure(error)
    Result.new(sent_count: 0, error: error)
  end
end
