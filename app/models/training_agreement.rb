class TrainingAgreement < ApplicationRecord
  STATUSES = %w[draft test published].freeze
  GRACE_PERIOD_RANGE = (0..365)

  belongs_to :training_topic
  has_many :sections, -> { order(:position, :id) },
           class_name: 'TrainingAgreementSection', dependent: :destroy, inverse_of: :training_agreement
  has_many :items, through: :sections

  accepts_nested_attributes_for :sections, allow_destroy: true

  enum :status, STATUSES.index_by(&:itself), default: 'draft', validate: true

  validates :training_topic_id, uniqueness: true
  validates :grace_period_days, numericality: { only_integer: true, in: GRACE_PERIOD_RANGE }
  validate :sections_named_when_several
  validate :published_has_an_item

  before_save :sync_published_at

  def self.create_draft_for!(topic)
    transaction do
      agreement = create!(training_topic: topic)
      agreement.sections.create!(position: 0)
      agreement
    end
  end

  # Nil unless this agreement is required, published, and the membership setting that arms
  # enforcement is on. Training does not read this; nothing is blocked on it yet.
  def enforcement_begins_on
    return unless required?
    return unless published? && published_at

    setting = MembershipSetting.instance
    return unless setting.training_agreement_enforcement_enabled?
    return if setting.training_agreement_enforcement_enabled_at.nil?

    starts = [published_at, setting.training_agreement_enforcement_enabled_at].max
    (starts + grace_period_days.days).to_date
  end

  def ordered_sections
    sections.reject(&:marked_for_destruction?).sort_by { |section| [section.position.to_i, section.id.to_i] }
  end

  private

  def sync_published_at
    if published?
      self.published_at = Time.current if will_save_change_to_status?
    else
      self.published_at = nil
    end
  end

  def sections_named_when_several
    kept = sections.reject(&:marked_for_destruction?)
    return if kept.size < 2

    blank = kept.select { |section| section.name.blank? }
    return if blank.empty?

    blank.each { |section| section.errors.add(:name, "can't be blank") }
    errors.add(:base, 'Each section needs a name when there is more than one')
  end

  def published_has_an_item
    return unless published?

    kept_items = sections.reject(&:marked_for_destruction?).flat_map do |section|
      section.items.reject(&:marked_for_destruction?)
    end
    return if kept_items.any? { |item| TrainingAgreements::Html.text(item.body_html).present? }

    errors.add(:base, 'A published agreement needs at least one item')
  end
end
