require 'test_helper'

class TrainingCatalogPublicViewTest < ActionDispatch::IntegrationTest
  setup do
    @offered = training_topics(:laser_cutting)
    @unoffered = training_topics(:electronics)

    @original_local_auth_enabled = Rails.application.config.x.local_auth.enabled
    Rails.application.config.x.local_auth.enabled = true
  end

  teardown do
    Rails.application.config.x.local_auth.enabled = @original_local_auth_enabled
  end

  test 'plain member does not get the public view button' do
    sign_in_as_plain_member
    get training_catalog_path

    assert_response :success
    assert_select "form[action='#{training_catalog_public_view_path}']", count: 0
  end

  test 'plain member cannot switch public view on' do
    sign_in_as_plain_member
    post training_catalog_public_view_path
    get training_catalog_path

    assert_select '#public-view-banner', count: 0
  end

  test 'admin public view hides unoffered topics and admin columns until switched off' do
    sign_in_as_admin
    get training_catalog_path
    assert_select "form[action='#{training_catalog_public_view_path}'] button[aria-pressed='false']"
    assert_match @unoffered.name, response.body
    assert_select 'th', text: 'Offered'
    assert_select 'th', text: 'Open'
    assert_select '#open-training-requests'

    post training_catalog_public_view_path
    assert_redirected_to training_catalog_path
    get training_catalog_path

    assert_select '#public-view-banner'
    assert_select "form[action='#{training_catalog_public_view_path}'] button[aria-pressed='true']"
    assert_no_match(/#{Regexp.escape(@unoffered.name)}/, response.body)
    assert_select 'th', text: 'Offered', count: 0
    assert_select 'th', text: 'Open', count: 0
    assert_select '#open-training-requests', count: 0
    assert_select 'a', text: /Record training/, count: 0

    post training_catalog_public_view_path
    get training_catalog_path

    assert_select '#public-view-banner', count: 0
    assert_match @unoffered.name, response.body
  end

  test 'public view carries into topic pages' do
    sign_in_as_admin
    post training_catalog_public_view_path

    get training_catalog_topic_path(@offered)
    assert_response :success
    assert_select '#public-view-banner'
    assert_select "a[href='#{edit_training_topic_path(@offered)}']", count: 0

    get training_catalog_topic_path(@unoffered)
    assert_redirected_to training_catalog_path
    assert_match(/public view/, flash[:alert])
  end

  test 'topic page shows the edit link again once public view is off' do
    sign_in_as_admin
    post training_catalog_public_view_path
    post training_catalog_public_view_path

    get training_catalog_topic_path(@offered)
    assert_select '#public-view-banner', count: 0
    assert_select "a[href='#{edit_training_topic_path(@offered)}']"
  end

  test 'trainer gets the public view button' do
    member = sign_in_as_plain_member
    TrainerCapability.create!(user: member, training_topic: @offered)

    get training_catalog_path
    assert_select "form[action='#{training_catalog_public_view_path}']"
  end

  test 'steward of a parent topic gets the public view button' do
    member = sign_in_as_plain_member
    parent = TrainingTopic.create!(name: 'Woodshop area', offered_to_members: true)
    TrainingTopic.create!(name: 'Bandsaw', parent: parent, offered_to_members: true)
    Training.create!(trainee: member, training_topic: parent, trainer: users(:one), trained_at: Time.current)

    get training_catalog_path
    assert_select "form[action='#{training_catalog_public_view_path}']"
  end

  test 'member trained only in a topic without subtopics does not get the button' do
    member = sign_in_as_plain_member
    Training.create!(trainee: member, training_topic: @offered, trainer: users(:one), trained_at: Time.current)

    get training_catalog_path
    assert_select "form[action='#{training_catalog_public_view_path}']", count: 0
  end
end
