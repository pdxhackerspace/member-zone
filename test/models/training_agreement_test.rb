require 'test_helper'
require_relative '../support/training_agreement_helper'

class TrainingAgreementTest < ActiveSupport::TestCase
  include TrainingAgreementHelper

  setup do
    @topics = agreement_topics
    @topic = @topics[:child]
    @user = agreement_user('Checker')
    @other = agreement_user('Other checker')
  end

  test 'a topic has one agreement and grace defaults to 30 days' do
    agreement = TrainingAgreement.create!(training_topic: @topic)

    assert_equal 'draft', agreement.status
    assert_not agreement.required?
    assert_equal 30, agreement.grace_period_days
    assert_raises(ActiveRecord::RecordInvalid) { TrainingAgreement.create!(training_topic: @topic) }
  end

  test 'a single section does not need a name and a second one does' do
    agreement = TrainingAgreement.create!(training_topic: @topic)
    agreement.sections.create!(position: 0)

    assert agreement.valid?

    agreement.sections.build(position: 1)

    assert_not agreement.valid?
    assert_includes agreement.errors[:base], 'Each section needs a name when there is more than one'

    agreement.sections.first.name = 'Shop rules'
    agreement.sections.last.name = 'Saw'

    assert agreement.valid?
  end

  test 'publishing requires an item and grace days stay in range' do
    agreement = TrainingAgreement.create!(training_topic: @topic)
    agreement.sections.create!(position: 0)

    assert_not agreement.update(status: 'published')
    assert_includes agreement.errors[:base], 'A published agreement needs at least one item'

    agreement.grace_period_days = 400

    assert_not agreement.valid?
  end

  test 'a trainers-only section forces its items' do
    _agreement, section, item = build_agreement(@topic)
    item.update!(trainers_only: false)
    section.update!(trainers_only: true)

    assert item.reload.for_trainers_only?

    section.update!(trainers_only: false)
    item.update!(trainers_only: true)

    assert item.reload.for_trainers_only?
  end

  test 'item html drops scripts and javascript links' do
    _agreement, section, _item = build_agreement(@topic)
    scripted = section.items.create!(body_html: '<p>ok</p><script>alert(1)</script>', position: 1)

    assert_includes scripted.body_html, 'ok'
    assert_not_includes scripted.body_html, 'script'
    assert_not_includes scripted.body_html, 'alert'

    linked = section.items.create!(body_html: '<p><a href="javascript:alert(1)">x</a></p>', position: 2)

    assert_not_includes linked.body_html.downcase, 'javascript:'
    assert_includes linked.body_html, 'x'
  end

  test 'changing wording clears checks and other edits do not' do
    _agreement, _section, item = build_agreement(@topic)
    item.acknowledgements.create!(user: @user)
    item.acknowledgements.create!(user: @other)

    item.update!(body_html: item.body_html)

    assert_equal 2, item.acknowledgements.count

    item.update!(trainers_only: true)

    assert_equal 2, item.acknowledgements.count

    item.acknowledgements.where(user: @user).destroy_all

    assert item.acknowledgements.exists?(user: @other)
    assert_not item.acknowledgements.exists?(user: @user)

    item.update!(body_html: '<p>Gloves too.</p>')

    assert_equal 0, item.acknowledgements.count
  end

  test 'deleting a section deletes its items and checks' do
    _agreement, section, item = build_agreement(@topic)
    ack = item.acknowledgements.create!(user: @user)

    section.destroy!

    assert_not TrainingAgreementItem.exists?(item.id)
    assert_not TrainingAgreementAcknowledgement.exists?(ack.id)
  end

  test 'enforcement date follows publish, the switch, and grace' do
    agreement, = build_agreement(@topic, required: true, grace_period_days: 30)
    setting = MembershipSetting.instance
    setting.update!(training_agreement_enforcement_enabled: false)

    assert_nil agreement.enforcement_begins_on

    travel_to Time.zone.parse('2026-01-01 12:00') do
      agreement.update!(status: 'published')
    end

    assert_nil agreement.reload.enforcement_begins_on

    travel_to Time.zone.parse('2026-02-15 12:00') do
      setting.update!(training_agreement_enforcement_enabled: true)
    end

    assert_equal Date.new(2026, 3, 17), agreement.reload.enforcement_begins_on

    published_at = agreement.published_at
    agreement.update!(grace_period_days: 10)

    assert_equal published_at, agreement.reload.published_at
    assert_equal Date.new(2026, 2, 25), agreement.enforcement_begins_on

    agreement.update!(required: false)

    assert_nil agreement.enforcement_begins_on

    agreement.update!(required: true, status: 'draft')

    assert_nil agreement.reload.published_at
    assert_nil agreement.enforcement_begins_on
  end

  test 'turning enforcement off and on again restarts the clock from the new day' do
    agreement, = build_agreement(@topic, required: true, grace_period_days: 30)
    travel_to Time.zone.parse('2025-12-01 09:00') do
      agreement.update!(status: 'published')
    end
    setting = MembershipSetting.instance

    travel_to Time.zone.parse('2026-01-01 09:00') do
      setting.update!(training_agreement_enforcement_enabled: true)
    end
    first_on = setting.reload.training_agreement_enforcement_enabled_at

    travel_to Time.zone.parse('2026-02-01 09:00') do
      setting.update!(training_agreement_enforcement_enabled: false)
    end

    assert_not setting.reload.training_agreement_enforcement_enabled?
    assert_equal first_on, setting.training_agreement_enforcement_enabled_at
    assert_nil agreement.reload.enforcement_begins_on

    travel_to Time.zone.parse('2026-03-15 09:00') do
      setting.update!(training_agreement_enforcement_enabled: true)
    end

    assert_equal Time.zone.parse('2026-03-15 09:00'), setting.reload.training_agreement_enforcement_enabled_at
    assert_equal Date.new(2026, 4, 14), agreement.reload.enforcement_begins_on
  end

  test 'publishing again stamps a new published_at' do
    agreement, = build_agreement(@topic)
    travel_to Time.zone.parse('2026-05-01 08:00') do
      agreement.update!(status: 'published')
    end
    first = agreement.reload.published_at

    travel_to Time.zone.parse('2026-06-01 08:00') do
      agreement.update!(status: 'test')
      agreement.update!(status: 'published')
    end

    assert_equal Time.zone.parse('2026-06-01 08:00'), agreement.reload.published_at
    assert_operator agreement.published_at, :>, first
  end
end
