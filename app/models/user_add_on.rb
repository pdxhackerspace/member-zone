class UserAddOn < ApplicationRecord
  STATUSES = %w[pending active ended declined].freeze
  HOLDING_STATUSES = %w[pending active].freeze
  PAYMENT_STATUSES = %w[not_tracked paid unpaid lapsed].freeze

  belongs_to :user
  belongs_to :add_on
  belongs_to :membership_plan, optional: true
  belongs_to :add_on_unit, optional: true
  belongs_to :approved_by, class_name: 'User', optional: true
  belongs_to :recharge_subscription, optional: true

  # Group removal can clear complimentary without a replacement plan. The staff form
  # still has to choose one.
  attr_accessor :allow_missing_plan

  enum :status, { pending: 'pending', active: 'active', ended: 'ended', declined: 'declined' }, validate: true
  enum :payment_status, {
    not_tracked: 'not_tracked', paid: 'paid', unpaid: 'unpaid', lapsed: 'lapsed'
  }, prefix: :payment, validate: true

  validates :add_on_unit_id, uniqueness: { conditions: -> { holding } }, allow_nil: true, if: :holding?
  validates :identifier, uniqueness: {
    scope: :add_on_id,
    case_sensitive: false,
    conditions: -> { holding.where.not(identifier: nil) },
    message: 'is already in use',
    allow_nil: true
  }, if: :holding?
  validate :payment_option_matches_add_on
  validate :identifier_matches_mode
  validate :unit_belongs_to_add_on

  before_validation :normalize_identifier
  before_validation :clear_plan_when_complimentary

  scope :holding, -> { where(status: HOLDING_STATUSES) }

  def holding?
    pending? || active?
  end

  def display_identifier
    add_on_unit&.label.presence || identifier
  end

  def cost_label
    return 'Complimentary' if complimentary?

    if membership_plan
      "$#{format('%.2f', membership_plan.cost)} / #{membership_plan.billing_label}"
    elsif add_on.free?
      'Free'
    else
      'TBD'
    end
  end

  private

  def normalize_identifier
    self.identifier = identifier.to_s.strip.presence
  end

  def clear_plan_when_complimentary
    self.membership_plan = nil if complimentary?
  end

  def payment_option_matches_add_on
    return if add_on.nil? || complimentary?

    unless add_on.priced?
      errors.add(:membership_plan, 'is not a payment option for this add-on') if membership_plan_id.present?
      return
    end

    return if membership_plan_id.blank? && allow_missing_plan
    return errors.add(:membership_plan, 'must be chosen') if membership_plan_id.blank?
    return if add_on.add_on_plans.exists?(membership_plan_id: membership_plan_id)

    errors.add(:membership_plan, 'is not a payment option for this add-on')
  end

  def identifier_matches_mode
    return if add_on.nil?

    case add_on.identifier_mode
    when 'none' then reject_identifier_and_unit
    when 'free_text' then require_free_text
    when 'inventory' then require_unit
    end
  end

  def reject_identifier_and_unit
    errors.add(:identifier, 'must be blank') if identifier.present?
    errors.add(:add_on_unit, 'must be blank') if add_on_unit_id.present?
  end

  def require_free_text
    errors.add(:identifier, "can't be blank") if identifier.blank?
    errors.add(:add_on_unit, 'must be blank') if add_on_unit_id.present?
  end

  def require_unit
    errors.add(:add_on_unit, "can't be blank") if add_on_unit_id.blank?
    errors.add(:identifier, 'must be blank') if identifier.present?
    return if add_on_unit.nil? || add_on_unit.active? || (!new_record? && !add_on_unit_id_changed?)

    errors.add(:add_on_unit, 'is not available')
  end

  def unit_belongs_to_add_on
    return if add_on_unit.nil? || add_on.nil? || add_on_unit.add_on_id == add_on_id

    errors.add(:add_on_unit, 'does not belong to this add-on')
  end
end
