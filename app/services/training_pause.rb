# Pauses or resumes a member's training in one topic.
#
# Pausing keeps the training record but stops it granting access: the member leaves the
# topic's trained-in Authentik groups and is no longer synced to access controllers that
# require the topic. Resuming restores both. Each change is journaled and emailed to the
# member; a pause always carries a reason, which the email repeats.
#
# Who may do this is decided by #permitted?: admins, the topic's trainers, and members
# trained in the topic's direct parent (who run that area). Nobody but an admin may pause
# or resume their own training, so a trainer cannot lift a pause placed on themselves.
class TrainingPause
  Result = Struct.new(:ok, :error, keyword_init: true) do
    def ok? = ok
  end

  def self.permitted?(actor:, trainee:, topic:)
    return false if trainee.nil?

    manages_topic?(actor:, topic:) && covers_trainee?(actor:, trainee:)
  end

  # Whether the actor may pause anyone's training in this topic. Lists call this once per
  # topic and covers_trainee? per row, rather than permitted? for every member.
  def self.manages_topic?(actor:, topic:)
    return false if actor.nil? || topic.nil?
    return true if actor.is_admin?

    TrainerCapability.exists?(user_id: actor.id, training_topic_id: topic.id) || topic.parent_held_by?(actor)
  end

  def self.covers_trainee?(actor:, trainee:)
    actor.is_admin? || actor.id != trainee.id
  end

  def initialize(trainee:, topic:, actor:)
    @trainee = trainee
    @topic = topic
    @actor = actor
  end

  def permitted?
    self.class.permitted?(actor: actor, trainee: trainee, topic: topic)
  end

  def pause!(reason:)
    reason = reason.to_s.strip
    return failure("You don't have permission to pause #{topic.name} training.") unless permitted?
    return failure('Give a reason for pausing this training.') if reason.blank?

    active = trainings.active.to_a
    return failure(not_trained_message) if trainings.none?
    return failure("#{trainee.display_name}'s #{topic.name} training is already paused.") if active.empty?

    now = Time.current
    Training.transaction do
      active.each { |training| training.update!(paused_at: now, paused_reason: reason, paused_by: actor) }
      journal!('training_paused', 'paused_by' => actor.display_name, 'paused_at' => now.iso8601, 'reason' => reason)
    end
    notify(:training_paused, reason: reason)
    Result.new(ok: true)
  end

  def resume!
    return failure("You don't have permission to resume #{topic.name} training.") unless permitted?

    paused = trainings.paused.to_a
    return failure(not_trained_message) if trainings.none?
    return failure("#{trainee.display_name}'s #{topic.name} training is not paused.") if paused.empty?

    now = Time.current
    Training.transaction do
      paused.each { |training| training.update!(paused_at: nil, paused_reason: nil, paused_by: nil) }
      journal!('training_resumed', 'resumed_by' => actor.display_name, 'resumed_at' => now.iso8601)
    end
    notify(:training_resumed)
    Result.new(ok: true)
  end

  private

  attr_reader :trainee, :topic, :actor

  def trainings
    Training.where(trainee: trainee, training_topic: topic)
  end

  def failure(message)
    Result.new(ok: false, error: message)
  end

  def not_trained_message
    "#{trainee.display_name} is not trained in #{topic.name}."
  end

  def journal!(action, details)
    Journal.create!(
      user: trainee,
      actor_user: actor,
      action: action,
      changes_json: { 'training' => { 'topic' => topic.name }.merge(details) },
      changed_at: Time.current,
      highlight: true
    )
  end

  def notify(action, reason: nil)
    return if trainee.email.blank?

    QueuedMail.enqueue(action, trainee,
                       reason: "#{action.to_s.humanize}: #{topic.name}",
                       training_topic: topic.name,
                       **{ pause_reason: reason }.compact)
  end
end
