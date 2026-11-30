class TrainingAgreementsController < AuthenticatedController
  ITEM_KEYS = %i[id body_html position trainers_only _destroy].freeze
  SECTION_KEYS = [
    :id, :name, :position, :trainers_only, :_destroy,
    { items_attributes: [ITEM_KEYS] }
  ].freeze

  before_action :set_topic
  before_action :set_agreement, except: %i[new create]
  before_action :require_manager!, only: %i[new create destroy]
  before_action :require_visible!, only: :show
  before_action :require_content_editor!, only: %i[edit update]

  helper_method :access

  def show
    @lines = access.visible_lines(@agreement)
    @checked_item_ids = checked_item_ids(@lines)
  end

  def new
    redirect_to edit_training_topic_agreement_path(@topic) if @topic.training_agreement
  end

  def edit; end

  def create
    if @topic.training_agreement
      redirect_to edit_training_topic_agreement_path(@topic)
      return
    end

    TrainingAgreement.create_draft_for!(@topic)
    redirect_to edit_training_topic_agreement_path(@topic), notice: 'Agreement started.'
  rescue ActiveRecord::RecordInvalid, ActiveRecord::RecordNotUnique
    redirect_to training_catalog_topic_path(@topic), alert: 'Could not start an agreement.'
  end

  def update
    editor = TrainingAgreements::Editor.new(agreement: @agreement, user: current_user, params: editor_params)
    if editor.settings_rejected?
      render :edit, status: :unprocessable_content
      return
    end

    editor.apply_structure!
    if editor.adding?
      render :edit
      return
    end

    if @agreement.save
      redirect_to training_topic_agreement_path(@topic), notice: 'Agreement saved.'
    else
      render :edit, status: :unprocessable_content
    end
  end

  def destroy
    @agreement.destroy!
    redirect_to training_catalog_topic_path(@topic), notice: 'Agreement deleted.'
  end

  private

  def set_topic
    @topic = TrainingTopic.find(params[:training_topic_id])
  end

  def set_agreement
    @agreement = TrainingAgreement.includes(sections: { items: :acknowledgements })
                                  .find_by(training_topic_id: @topic.id)
    redirect_to training_catalog_topic_path(@topic), alert: 'This topic has no agreement.' unless @agreement
  end

  def require_manager!
    return if access.manage?(@topic)

    redirect_to training_catalog_topic_path(@topic), alert: 'You do not have permission to manage this agreement.'
  end

  def require_visible!
    return if access.visible?(@agreement)

    redirect_to training_catalog_topic_path(@topic), alert: 'That agreement is not available.'
  end

  def require_content_editor!
    return if access.edit_content?(@agreement)

    redirect_to training_catalog_topic_path(@topic), alert: 'You do not have permission to edit this agreement.'
  end

  def access
    @access ||= TrainingAgreements::Access.new(current_user)
  end

  def editor_params
    {
      training_agreement: agreement_attributes,
      add_section: params[:add_section],
      add_item: params[:add_item],
      move: params[:move]
    }
  end

  def agreement_attributes
    return {} if params[:training_agreement].blank?

    params.expect(training_agreement: [
                    :status, :required, :grace_period_days, :trainers_can_edit,
                    { sections_attributes: [SECTION_KEYS] }
                  ])
  end

  def checked_item_ids(lines)
    lines.flat_map { |_section, items| items }.each_with_object(Set.new) do |item, ids|
      ids << item.id if item.acknowledgements.any? { |ack| ack.user_id == current_user.id }
    end
  end
end
