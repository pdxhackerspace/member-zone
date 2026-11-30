class TrainingAgreementAcknowledgementsController < AuthenticatedController
  before_action :set_topic
  before_action :set_agreement
  before_action :set_item
  before_action :require_item_visible!

  def create
    @item.acknowledgements.find_or_create_by!(user: current_user)
    redirect_to training_topic_agreement_path(@topic)
  rescue ActiveRecord::RecordNotUnique
    redirect_to training_topic_agreement_path(@topic)
  end

  def destroy
    @item.acknowledgements.where(user: current_user).destroy_all
    redirect_to training_topic_agreement_path(@topic)
  end

  private

  def set_topic
    @topic = TrainingTopic.find(params[:training_topic_id])
  end

  def set_agreement
    @agreement = @topic.training_agreement
    redirect_to training_catalog_topic_path(@topic), alert: 'This topic has no agreement.' unless @agreement
  end

  def set_item
    @item = @agreement.items.find(params[:item_id])
  end

  def require_item_visible!
    return if TrainingAgreements::Access.new(current_user).show_item?(@item, agreement: @agreement)

    redirect_to training_catalog_topic_path(@topic), alert: 'That agreement is not available.'
  end
end
