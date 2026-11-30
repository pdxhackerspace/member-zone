# Sets or clears a training topic's "enforced" flag, and optionally emails members about it.
#
# The flag only informs members; nothing in Member Zone acts on it. It is kept off the topic
# settings form because the people allowed to change it — administrators and members trained in
# the topic's parent — are not the same people who may edit the rest of the topic.
class TrainingTopicEnforcementsController < AuthenticatedController
  before_action :set_training_topic
  before_action :require_enforcement_permission!

  def update
    enforced = ActiveModel::Type::Boolean.new.cast(params.dig(:enforcement, :enforced)) || false

    if enforced == @training_topic.enforced?
      redirect_back_or_to fallback_path, notice: "#{@training_topic.name} is already #{state_label(enforced)}."
      return
    end

    @training_topic.update!(enforced: enforced)
    queued = queue_notice(enforced)
    redirect_back_or_to fallback_path, notice: update_notice(enforced, queued)
  end

  private

  def set_training_topic
    @training_topic = TrainingTopic.find(params[:training_topic_id])
  end

  # Resolved against the real signed-in account, so impersonating a member trained in the parent
  # never lends an administrator's session that member's say, nor the other way round.
  def require_enforcement_permission!
    return if @training_topic.enforcement_editable_by?(true_user)

    redirect_to root_path, alert: "You don't have permission to change whether that topic is enforced."
  end

  def queue_notice(enforced)
    audience = params.dig(:enforcement, :notify).to_s
    return false unless TrainingTopics::EnforcementNotice::AUDIENCES.include?(audience)

    TrainingTopics::EnforcementNoticeJob.perform_later(@training_topic.id, enforced, audience)
    true
  end

  def update_notice(enforced, queued)
    notice = "#{@training_topic.name} is now #{state_label(enforced)}."
    queued ? "#{notice} Members are being notified." : notice
  end

  def state_label(enforced)
    enforced ? 'enforced' : 'not enforced'
  end

  def fallback_path
    training_catalog_topic_path(@training_topic)
  end
end
