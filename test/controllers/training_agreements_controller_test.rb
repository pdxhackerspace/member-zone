require 'test_helper'
require_relative '../support/training_agreement_helper'

class TrainingAgreementsControllerTest < ActionDispatch::IntegrationTest
  include TrainingAgreementHelper

  setup do
    @original_local_auth_enabled = Rails.application.config.x.local_auth.enabled
    Rails.application.config.x.local_auth.enabled = true
    @topics = agreement_topics
    @child = @topics[:child]
  end

  teardown do
    Rails.application.config.x.local_auth.enabled = @original_local_auth_enabled
  end

  test 'a parent trainee can start an agreement and a member cannot' do
    member = sign_in_as_plain_member

    assert_no_difference -> { TrainingAgreement.count } do
      post training_topic_agreement_path(@child)
    end
    assert_redirected_to training_catalog_topic_path(@child)
    assert_nil @child.reload.training_agreement

    train_on(member, @topics[:root])

    assert_difference -> { TrainingAgreement.count }, 1 do
      post training_topic_agreement_path(@child)
    end
    assert_redirected_to edit_training_topic_agreement_path(@child)
    follow_redirect!
    assert_response :success
    assert_match 'Grace period', response.body
    assert_equal 'draft', @child.reload.training_agreement.status
    assert_equal 1, @child.training_agreement.sections.count
    assert_nil @child.training_agreement.sections.first.name
  end

  test 'catalog hides an agreement from a member and shows a draft to a parent trainee' do
    _agreement, = build_agreement(@child, status: 'published')
    member = sign_in_as_plain_member

    get training_catalog_path
    assert_select 'a[href=?]', training_topic_agreement_path(@child), count: 0

    get training_catalog_topic_path(@child)
    assert_select '#topic-agreement', count: 0

    train_on(member, @topics[:root])
    @child.training_agreement.update!(status: 'draft')

    get training_catalog_path
    assert_select 'a[href=?]', training_topic_agreement_path(@child)

    get training_catalog_topic_path(@child)
    assert_select '#topic-agreement'
  end

  test 'a trainer sees a test agreement but not a draft' do
    member = sign_in_as_plain_member
    make_trainer(member, @child)
    build_agreement(@child, status: 'draft', trainers_can_edit: true)

    get training_catalog_path
    assert_select 'a[href=?]', training_topic_agreement_path(@child), count: 0

    get training_topic_agreement_path(@child)
    assert_redirected_to training_catalog_topic_path(@child)

    @child.training_agreement.update!(status: 'test')

    get training_catalog_path
    assert_select 'a[href=?]', training_topic_agreement_path(@child)

    get training_catalog_topic_path(@child)
    assert_select '#topic-agreement'
    assert_select 'a[href=?]', edit_training_topic_agreement_path(@child)
  end

  test 'a trainer with the flag can edit items but not status, and cannot delete the agreement' do
    member = sign_in_as_plain_member
    make_trainer(member, @child)
    agreement, section, item = build_agreement(@child, status: 'test', trainers_can_edit: true)

    patch training_topic_agreement_path(@child), params: {
      training_agreement: {
        status: 'published',
        sections_attributes: {
          section.id.to_s => {
            id: section.id, position: 0,
            items_attributes: { item.id.to_s => { id: item.id, body_html: '<p>Gloves</p>', position: 0 } }
          }
        }
      }
    }

    assert_response :unprocessable_content
    assert_equal 'test', agreement.reload.status
    assert_not_includes item.reload.body_html, 'Gloves'

    patch training_topic_agreement_path(@child), params: {
      training_agreement: {
        sections_attributes: {
          section.id.to_s => {
            id: section.id, position: 0,
            items_attributes: { item.id.to_s => { id: item.id, body_html: '<p>Gloves</p>', position: 0 } }
          }
        }
      }
    }

    assert_redirected_to training_topic_agreement_path(@child)
    assert_includes item.reload.body_html, 'Gloves'
    assert_equal 'test', agreement.reload.status

    delete training_topic_agreement_path(@child)

    assert TrainingAgreement.exists?(agreement.id)
  end

  test 'a trainer cannot edit items when the flag is off' do
    member = sign_in_as_plain_member
    make_trainer(member, @child)
    _agreement, _section, item = build_agreement(@child, status: 'test', trainers_can_edit: false)

    patch training_topic_agreement_path(@child), params: {
      training_agreement: { sections_attributes: { '0' => { body_html: '<p>Gloves</p>' } } }
    }

    assert_redirected_to training_catalog_topic_path(@child)
    assert_not_includes item.reload.body_html, 'Gloves'
  end

  test 'checks are per person' do
    member = sign_in_as_plain_member
    train_on(member, @topics[:root])
    _agreement, _section, item = build_agreement(@child, status: 'draft')

    post training_topic_agreement_item_acknowledgement_path(@child, item)
    assert_redirected_to training_topic_agreement_path(@child)
    follow_redirect!
    assert_response :success
    assert_match 'Wear goggles', response.body
    assert item.acknowledgements.exists?(user: member)

    admin = sign_in_as_admin
    post training_topic_agreement_item_acknowledgement_path(@child, item)

    assert item.acknowledgements.exists?(user: member)
    assert item.acknowledgements.exists?(user: admin)

    sign_in_as_plain_member
    delete training_topic_agreement_item_acknowledgement_path(@child, item)

    assert_not item.acknowledgements.exists?(user: member)
    assert item.acknowledgements.exists?(user: admin)
  end

  test 'a member cannot check an agreement they cannot see' do
    sign_in_as_plain_member
    _agreement, _section, item = build_agreement(@child, status: 'published')

    post training_topic_agreement_item_acknowledgement_path(@child, item)

    assert_redirected_to training_catalog_topic_path(@child)
    assert_equal 0, item.acknowledgements.count
  end

  test 'moving an item swaps its order' do
    member = sign_in_as_plain_member
    train_on(member, @topics[:root])
    _agreement, section, first = build_agreement(@child)
    second = section.items.create!(body_html: '<p>Second line.</p>', position: 1)

    patch training_topic_agreement_path(@child), params: { move: 'item:0:1:up' }

    assert_redirected_to training_topic_agreement_path(@child)
    assert_equal 0, second.reload.position
    assert_equal 1, first.reload.position
  end

  test 'profile lists a subtopic agreement under the parent topic the member is trained in' do
    member = sign_in_as_plain_member
    train_on(member, @topics[:root])
    build_agreement(@child, status: 'draft')

    get user_path(member)

    assert_response :success
    assert_select 'a[href=?]', training_topic_agreement_path(@child), text: /#{Regexp.escape(@child.name)} agreement/
  end
end
