require 'test_helper'

class TrainingPauseTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  setup do
    EmailTemplate.seed_defaults!
    @topic = training_topics(:laser_cutting)
    @trainee = users(:one)
    @trainer = users(:two)
    @bystander = users(:three)
    TrainerCapability.create!(user: @trainer, training_topic: @topic)
    @training = Training.create!(trainee: @trainee, training_topic: @topic, trained_at: 1.week.ago)
  end

  test 'a trainer pauses with a reason, journaled and emailed' do
    result = nil
    assert_difference -> { QueuedMail.where(mailer_action: 'training_paused').count }, 1 do
      assert_difference -> { Journal.where(user: @trainee, action: 'training_paused').count }, 1 do
        result = pause_by(@trainer).pause!(reason: 'Left it running <unattended>')
      end
    end

    assert result.ok?
    @training.reload
    assert @training.paused?
    assert_equal 'Left it running <unattended>', @training.paused_reason
    assert_equal @trainer, @training.paused_by

    journal = Journal.where(user: @trainee, action: 'training_paused').last
    assert_equal 'Left it running <unattended>', journal.changes_json.dig('training', 'reason')
    assert journal.highlight?

    mail = QueuedMail.where(mailer_action: 'training_paused').last
    assert_includes mail.body_html, 'Left it running &lt;unattended&gt;'
    assert_includes mail.body_text, 'Left it running <unattended>'
  end

  test 'pausing requires a reason' do
    result = pause_by(@trainer).pause!(reason: '  ')

    assert_not result.ok?
    assert_not @training.reload.paused?
  end

  test 'resuming clears the pause, journals, and emails' do
    pause_by(@trainer).pause!(reason: 'Safety review')

    assert_difference -> { QueuedMail.where(mailer_action: 'training_resumed').count }, 1 do
      assert_difference -> { Journal.where(user: @trainee, action: 'training_resumed').count }, 1 do
        assert pause_by(@trainer).resume!.ok?
      end
    end

    @training.reload
    assert_not @training.paused?
    assert_nil @training.paused_reason
    assert_nil @training.paused_by
  end

  test 'cannot pause twice or resume an active training' do
    assert_not pause_by(@trainer).resume!.ok?
    pause_by(@trainer).pause!(reason: 'Safety review')
    assert_not pause_by(@trainer).pause!(reason: 'Again').ok?
  end

  test 'a member trained in the parent topic may pause' do
    parent = TrainingTopic.create!(name: 'Laser area')
    @topic.update!(parent: parent)
    Training.create!(trainee: @bystander, training_topic: parent, trained_at: 1.week.ago)

    assert TrainingPause.permitted?(actor: @bystander, trainee: @trainee, topic: @topic)
  end

  test 'a paused parent training does not confer the right to pause' do
    parent = TrainingTopic.create!(name: 'Laser area')
    @topic.update!(parent: parent)
    Training.create!(trainee: @bystander, training_topic: parent, trained_at: 1.week.ago,
                     paused_at: Time.current, paused_reason: 'Hold', paused_by: @trainer)

    assert_not TrainingPause.permitted?(actor: @bystander, trainee: @trainee, topic: @topic)
  end

  test 'unrelated members cannot pause and the attempt changes nothing' do
    assert_not TrainingPause.permitted?(actor: @bystander, trainee: @trainee, topic: @topic)
    assert_not pause_by(@bystander).pause!(reason: 'Nope').ok?
    assert_not @training.reload.paused?
  end

  test 'admins may pause anyone, including themselves' do
    admin = @bystander
    admin.update!(is_admin: true)
    Training.create!(trainee: admin, training_topic: @topic, trained_at: 1.week.ago)

    assert TrainingPause.permitted?(actor: admin, trainee: @trainee, topic: @topic)
    assert TrainingPause.permitted?(actor: admin, trainee: admin, topic: @topic)
  end

  test 'a trainer cannot pause or resume their own training' do
    Training.create!(trainee: @trainer, training_topic: @topic, trained_at: 1.week.ago)

    assert_not TrainingPause.permitted?(actor: @trainer, trainee: @trainer, topic: @topic)
  end

  test 'pausing and resuming re-sync Authentik groups and access controllers' do
    # laser_controller requires laser_cutting in the fixtures.
    clear_enqueued_jobs

    pause_by(@trainer).pause!(reason: 'Safety review')

    assert_access_syncs_enqueued
    clear_enqueued_jobs

    pause_by(@trainer).resume!

    assert_access_syncs_enqueued
  end

  test 'a failed pause enqueues no syncs' do
    clear_enqueued_jobs

    pause_by(@bystander).pause!(reason: 'Nope')

    assert_no_enqueued_jobs(only: [Authentik::ApplicationGroupMembershipSyncJob, AccessControllerTrainingSyncJob,
                                   Authentik::UserSyncJob])
  end

  private

  def assert_access_syncs_enqueued
    assert_enqueued_with(job: Authentik::ApplicationGroupMembershipSyncJob, args: [%w[trained_in]])
    assert_enqueued_with(job: Authentik::UserSyncJob, args: [@trainee.id, %w[trained_on]])
    assert_enqueued_with(job: AccessControllerTrainingSyncJob, args: [@topic.id])
  end

  def pause_by(actor)
    TrainingPause.new(trainee: @trainee, topic: @topic, actor: actor)
  end
end
