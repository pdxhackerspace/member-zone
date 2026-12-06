# Open training requests a trainer or admin can see on the training catalog.
#
# Administrators see every topic. A trainer sees only the topics they can train,
# so another topic's queue stays off their list and out of the count column.
class TrainingCatalogOpenRequests
  def initialize(viewer)
    @viewer = viewer
  end

  def shown?
    viewer.persisted? && (viewer.is_admin? || viewer.trainer_capabilities.exists?)
  end

  def requests
    @requests ||= visible_scope.includes(:user, :training_topic, :responded_by)
                               .order(created_at: :desc)
                               .to_a
  end

  # Nil when this viewer should not learn that the topic has requests.
  def count_for(topic)
    return unless countable?(topic)

    counts_by_topic[topic.id].to_i
  end

  def attention?(topic)
    shown? && count_for(topic).to_i.positive?
  end

  def cell_class(topic)
    count = count_for(topic)
    return if count.nil?
    return 'muted-num' if count.zero?

    'fw-medium'
  end

  private

  attr_reader :viewer

  def countable?(topic)
    viewer.is_admin? || trainer_topic_ids.include?(topic.id)
  end

  def counts_by_topic
    @counts_by_topic ||= requests.group_by(&:training_topic_id).transform_values(&:size)
  end

  def visible_scope
    scope = TrainingRequest.open_for_trainers
    return scope if viewer.is_admin?

    scope.where(training_topic_id: trainer_topic_ids)
  end

  def trainer_topic_ids
    @trainer_topic_ids ||= viewer.training_topics.ids.to_set
  end
end
