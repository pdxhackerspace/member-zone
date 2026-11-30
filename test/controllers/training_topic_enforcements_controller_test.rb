require 'test_helper'

class TrainingTopicEnforcementsControllerTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  setup do
    ENV['LOCAL_AUTH_ENABLED'] = 'true'
    Rails.application.config.x.local_auth.enabled = true
    @parent = training_topics(:woodworking)
    @subtopic = TrainingTopic.create!(name: 'Table saw', parent: @parent)
  end

  teardown do
    ENV.delete('LOCAL_AUTH_ENABLED')
  end

  test 'an administrator can mark a topic enforced' do
    sign_in_as_admin

    patch training_topic_enforcement_path(@subtopic), params: { enforcement: { enforced: '1', notify: 'none' } }

    assert_redirected_to training_catalog_topic_path(@subtopic)
    assert_predicate @subtopic.reload, :enforced?
  end

  test 'a member trained in the parent topic can set and clear enforcement' do
    member = sign_in_as_plain_member
    Training.create!(trainee: member, training_topic: @parent, trained_at: Time.current)

    patch training_topic_enforcement_path(@subtopic), params: { enforcement: { enforced: '1' } }
    assert_predicate @subtopic.reload, :enforced?

    patch training_topic_enforcement_path(@subtopic), params: { enforcement: { enforced: '0' } }
    assert_not_predicate @subtopic.reload, :enforced?
  end

  test 'a member not trained in the parent cannot change enforcement' do
    sign_in_as_plain_member

    patch training_topic_enforcement_path(@subtopic), params: { enforcement: { enforced: '1' } }

    assert_redirected_to root_path
    assert_not_predicate @subtopic.reload, :enforced?
  end

  test 'training in the topic itself does not confer the right to change it' do
    member = sign_in_as_plain_member
    Training.create!(trainee: member, training_topic: @subtopic, trained_at: Time.current)

    patch training_topic_enforcement_path(@subtopic), params: { enforcement: { enforced: '1' } }

    assert_redirected_to root_path
    assert_not_predicate @subtopic.reload, :enforced?
  end

  test 'notifying queues the enforcement notice job with the chosen audience' do
    sign_in_as_admin

    assert_enqueued_with(job: TrainingTopics::EnforcementNoticeJob, args: [@subtopic.id, true, 'members']) do
      patch training_topic_enforcement_path(@subtopic), params: { enforcement: { enforced: '1', notify: 'members' } }
    end
    assert_match(/being notified/, flash[:notice])
  end

  test 'choosing no email queues nothing' do
    sign_in_as_admin

    assert_no_enqueued_jobs(only: TrainingTopics::EnforcementNoticeJob) do
      patch training_topic_enforcement_path(@subtopic), params: { enforcement: { enforced: '1', notify: 'none' } }
    end
  end

  test 'a submission that does not change the flag sends nothing' do
    @subtopic.update!(enforced: true)
    sign_in_as_admin

    assert_no_enqueued_jobs(only: TrainingTopics::EnforcementNoticeJob) do
      patch training_topic_enforcement_path(@subtopic), params: { enforcement: { enforced: '1', notify: 'members' } }
    end
    assert_match(/already enforced/, flash[:notice])
  end

  test 'the topic settings form cannot set enforcement' do
    sign_in_as_admin

    patch training_topic_path(@subtopic), params: { training_topic: { name: 'Table saw', enforced: '1' } }

    assert_not_predicate @subtopic.reload, :enforced?
  end

  test 'the catalog shows the badge and, to a parent trainee, the enforcement control' do
    @subtopic.update!(enforced: true)
    member = sign_in_as_plain_member
    Training.create!(trainee: member, training_topic: @parent, trained_at: Time.current)

    get training_catalog_topic_path(@subtopic)

    assert_response :success
    assert_select 'span.badge', text: /Enforced/
    assert_select "form[action='#{training_topic_enforcement_path(@subtopic)}']"
  end

  test 'the catalog hides the enforcement control from other members' do
    sign_in_as_plain_member
    Training.create!(trainee: User.find_by!(authentik_id: "local:#{local_accounts(:regular_member).id}"),
                     training_topic: @subtopic, trained_at: Time.current)

    get training_catalog_topic_path(@subtopic)

    assert_response :success
    assert_select "form[action='#{training_topic_enforcement_path(@subtopic)}']", count: 0
  end
end
