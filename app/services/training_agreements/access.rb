module TrainingAgreements
  # Who may manage, edit, or see a topic's agreement.
  #
  # Managers are admins, and anyone trained in a subtopic's direct parent. Root topics have
  # no parent, so only an admin manages those. A trainer of the topic sees test and published
  # agreements, and may edit the sections and items only when the agreement says so. Ordinary
  # members see nothing in this phase, including a published agreement.
  class Access
    def initialize(user)
      @user = user
    end

    def manage?(topic)
      return false if @user.nil? || topic.nil?
      return true if @user.admin?

      topic.parent_id.present? && trained_topic_ids.include?(topic.parent_id)
    end

    def visible?(agreement)
      return false if agreement.nil? || @user.nil?
      return true if manage?(agreement.training_topic)
      return false unless agreement.test? || agreement.published?

      trainer_of?(agreement.training_topic)
    end

    def edit_content?(agreement)
      return false unless visible?(agreement)
      return true if manage?(agreement.training_topic)

      agreement.trainers_can_edit?
    end

    # Trainers-only lines are for managers and for trainers of this topic. Anyone else who
    # can open the agreement (nobody, until members are shown agreements) does not see them.
    def show_item?(item, agreement:)
      return false unless visible?(agreement)
      return true unless item.for_trainers_only?

      manage?(agreement.training_topic) || trainer_of?(agreement.training_topic)
    end

    def visible_lines(agreement)
      return [] unless visible?(agreement)

      agreement.ordered_sections.filter_map do |section|
        items = section.ordered_items.select { |item| show_item?(item, agreement: agreement) }
        [section, items] if items.any?
      end
    end

    def visible_topic_ids(topic_ids)
      ids = Array(topic_ids).compact
      return Set.new if ids.empty? || @user.nil?

      TrainingAgreement.where(training_topic_id: ids).includes(:training_topic)
                       .each_with_object(Set.new) do |agreement, visible|
        visible << agreement.training_topic_id if visible?(agreement)
      end
    end

    # Agreements to list under topics this person is trained in. A subtopic agreement is
    # listed under the parent when they are not also trained in the subtopic.
    def profile_agreements(trained_topics)
      topics = Array(trained_topics).compact.uniq(&:id)
      return {} if topics.empty? || @user.nil?

      trained_ids = topics.map(&:id)
      child_pairs = TrainingTopic.where(parent_id: trained_ids).where.not(id: trained_ids).pluck(:id, :parent_id)
      agreements = agreements_by_topic(trained_ids + child_pairs.map(&:first))
      children_by_parent = child_pairs.group_by(&:last)

      topics.index_with { |topic| profile_list(topic, agreements, children_by_parent) }
    end

    private

    def profile_list(topic, agreements, children_by_parent)
      list = []
      own = agreements[topic.id]
      list << own if visible?(own)
      Array(children_by_parent[topic.id]).map(&:first).each do |child_id|
        child_agreement = agreements[child_id]
        list << child_agreement if visible?(child_agreement)
      end
      list
    end

    def agreements_by_topic(ids)
      TrainingAgreement.where(training_topic_id: ids).includes(:training_topic).index_by(&:training_topic_id)
    end

    def trainer_of?(topic)
      trainer_topic_ids.include?(topic.id)
    end

    def trained_topic_ids
      @trained_topic_ids ||= Training.where(trainee_id: @user.id).pluck(:training_topic_id).to_set
    end

    def trainer_topic_ids
      @trainer_topic_ids ||= TrainerCapability.where(user_id: @user.id).pluck(:training_topic_id).to_set
    end
  end
end
