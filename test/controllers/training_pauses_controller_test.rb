require 'test_helper'

class TrainingPausesControllerTest < ActionDispatch::IntegrationTest
  setup do
    EmailTemplate.seed_defaults!
    @topic = training_topics(:laser_cutting)
    @trainee = users(:one)
    @training = Training.create!(trainee: @trainee, training_topic: @topic, trained_at: 1.week.ago)
    ENV['LOCAL_AUTH_ENABLED'] = 'true'
    Rails.application.config.x.local_auth.enabled = true
  end

  teardown do
    ENV.delete('LOCAL_AUTH_ENABLED')
  end

  test 'a trainer pauses and resumes from the topic page' do
    sign_in_as_trainer

    post training_topic_pause_training_path(@topic, user_id: @trainee.id, return_to: 'topic'),
         params: { reason: 'Safety review' }
    assert_redirected_to edit_training_topic_path(@topic)
    assert @training.reload.paused?
    assert_equal 'Safety review', @training.paused_reason

    delete training_topic_resume_training_path(@topic, user_id: @trainee.id)
    assert_redirected_to training_catalog_topic_path(@topic, anchor: 'trained-members')
    assert_not @training.reload.paused?
  end

  test 'a pause without a reason is refused' do
    sign_in_as_trainer

    post training_topic_pause_training_path(@topic, user_id: @trainee.id), params: { reason: '' }
    assert_not @training.reload.paused?
    assert_equal 'Give a reason for pausing this training.', flash[:alert]
  end

  test 'a regular member cannot pause' do
    post local_login_path, params: { session: { email: 'member@example.com', password: 'memberpassword123' } }

    post training_topic_pause_training_path(@topic, user_id: @trainee.id), params: { reason: 'Because' }
    assert_not @training.reload.paused?
  end

  test 'the catalog page shows pause buttons to a trainer' do
    sign_in_as_trainer

    get training_catalog_topic_path(@topic)
    assert_response :success
    assert_select '#pauseTrainingModal'
    pause_url = training_topic_pause_training_path(@topic, user_id: @trainee.id, return_to: 'catalog')
    assert_select "button[data-pause-url='#{pause_url}']"
  end

  private

  def sign_in_as_trainer
    post local_login_path, params: {
      session: { email: 'trainer@example.com', password: 'trainerpassword123' }
    }
    user = User.find_by('authentik_id LIKE ?', "local:#{local_accounts(:trainer_account).id}")
    TrainerCapability.find_or_create_by!(user: user, training_topic: @topic)
    user
  end
end
