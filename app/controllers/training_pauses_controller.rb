# Pauses and resumes one member's training in one topic. TrainingPause decides who may:
# admins, the topic's trainers, and members trained in its parent topic. The check runs
# against the real account, never an impersonated one.
class TrainingPausesController < AuthenticatedController
  before_action :set_training_topic
  before_action :set_trainee

  def create
    result = training_pause.pause!(reason: params[:reason])
    respond(result, "Paused #{@trainee.display_name}'s #{@training_topic.name} training.")
  end

  def destroy
    result = training_pause.resume!
    respond(result, "Resumed #{@trainee.display_name}'s #{@training_topic.name} training.")
  end

  private

  def training_pause
    TrainingPause.new(trainee: @trainee, topic: @training_topic, actor: true_user)
  end

  def respond(result, notice)
    if result.ok?
      redirect_to return_path, notice: notice
    else
      redirect_to return_path, alert: result.error
    end
  end

  def set_training_topic
    @training_topic = TrainingTopic.find(params[:training_topic_id])
  rescue ActiveRecord::RecordNotFound
    redirect_to training_catalog_path, alert: 'Training topic not found.'
  end

  def set_trainee
    @trainee = User.find(params[:user_id])
  rescue ActiveRecord::RecordNotFound
    redirect_to training_catalog_path, alert: 'Member not found.'
  end

  def return_path
    case params[:return_to]
    when 'topic' then edit_training_topic_path(@training_topic)
    when 'profile' then user_path(@trainee, anchor: 'training-access-section')
    else training_catalog_topic_path(@training_topic, anchor: 'trained-members')
    end
  end
end
