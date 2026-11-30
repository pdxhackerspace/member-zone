require 'test_helper'
require_relative '../../support/training_agreement_helper'

class TrainingAgreementAccessTest < ActiveSupport::TestCase
  include TrainingAgreementHelper

  setup do
    @topics = agreement_topics
    @parent = agreement_user('Parent trainee')
    @trainer = agreement_user('Topic trainer')
    @member = agreement_user('Trained member')
    @admin = agreement_user('Admin', admin: true)
    train_on(@parent, @topics[:root])
    train_on(@member, @topics[:child])
    make_trainer(@trainer, @topics[:child])
  end

  test 'a parent trainee manages the child and not the root, grandchild, or another topic' do
    access = TrainingAgreements::Access.new(@parent)

    assert access.manage?(@topics[:child])
    assert_not access.manage?(@topics[:root])
    assert_not access.manage?(@topics[:grandchild])
    assert_not access.manage?(@topics[:other])
  end

  test 'an admin manages a root topic' do
    access = TrainingAgreements::Access.new(@admin)

    assert access.manage?(@topics[:root])
    assert access.manage?(@topics[:child])
  end

  test 'a trainer sees test and published agreements but not a draft' do
    draft, = build_agreement(@topics[:child], status: 'draft')
    access = TrainingAgreements::Access.new(@trainer)

    assert_not access.visible?(draft)

    draft.update!(status: 'test')

    assert access.visible?(draft)
    assert_not access.edit_content?(draft)

    draft.update!(status: 'published', trainers_can_edit: true)

    assert access.visible?(draft)
    assert access.edit_content?(draft)
  end

  test 'a trainer cannot manage settings even when they can edit items' do
    agreement, = build_agreement(@topics[:child], status: 'test', trainers_can_edit: true)
    access = TrainingAgreements::Access.new(@trainer)

    assert access.edit_content?(agreement)
    assert_not access.manage?(@topics[:child])
  end

  test 'a trained member who is not a trainer sees no status' do
    access = TrainingAgreements::Access.new(@member)
    agreement, = build_agreement(@topics[:other])

    %w[draft test published].each do |status|
      agreement.update!(status: status)

      assert_not access.visible?(agreement), status
    end
  end

  test 'trainers-only items are hidden from a member and shown to a trainer and the parent' do
    agreement, section, item = build_agreement(@topics[:child], status: 'test')
    section.update!(trainers_only: true)
    item.reload

    member_access = TrainingAgreements::Access.new(@member)
    trainer_access = TrainingAgreements::Access.new(@trainer)
    parent_access = TrainingAgreements::Access.new(@parent)

    assert_not member_access.show_item?(item, agreement: agreement)
    assert trainer_access.show_item?(item, agreement: agreement)
    assert parent_access.show_item?(item, agreement: agreement)
  end

  test 'a subtopic agreement is listed under the parent unless the person is trained in the subtopic' do
    agreement, = build_agreement(@topics[:child], status: 'draft')
    parent_list = TrainingAgreements::Access.new(@parent).profile_agreements([@topics[:root]])

    assert_equal [agreement], parent_list[@topics[:root]]

    train_on(@parent, @topics[:child])
    both = TrainingAgreements::Access.new(@parent).profile_agreements([@topics[:root], @topics[:child]])

    assert_empty both[@topics[:root]]
    assert_equal [agreement], both[@topics[:child]]
  end
end
