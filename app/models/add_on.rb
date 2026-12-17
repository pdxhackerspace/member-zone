class AddOn < ApplicationRecord
  APPROVAL_MODES = %w[immediate requires_approval].freeze
  IDENTIFIER_MODES = %w[none free_text inventory].freeze

  has_many :add_on_plans, dependent: :destroy, autosave: true
  has_many :membership_plans, through: :add_on_plans
  has_many :add_on_complimentary_groups, dependent: :destroy, autosave: true
  has_many :complimentary_groups, through: :add_on_complimentary_groups, source: :application_group
  has_many :add_on_units, dependent: :destroy
  has_many :user_add_ons, dependent: :restrict_with_error

  enum :approval_mode, { immediate: 'immediate', requires_approval: 'requires_approval' }, validate: true
  enum :identifier_mode, { none: 'none', free_text: 'free_text', inventory: 'inventory' },
       prefix: :identifier, validate: true
  enum :cost_mode, { tbd: 'tbd', free: 'free' }, prefix: :cost, default: 'tbd', validate: true

  validates :name, presence: true, uniqueness: true
  validates :category, presence: true
  validates :identifier_label, presence: true, unless: :identifier_none?
  validates :display_order, numericality: { only_integer: true, greater_than_or_equal_to: 1 }
  validate :supplementary_plans_only
  validate :identifier_mode_locked_while_held, on: :update

  scope :ordered, -> { order(:display_order, :name) }
  # Enabled add-ons are the ones members can newly choose. Existing holdings stay either way.
  scope :visible, -> { where(visible: true) }

  # A checked plan is the price. With none, the add-on is free only when someone said so.
  def priced?
    add_on_plans.any? { |plan| !plan.marked_for_destruction? }
  end

  def free?
    cost_free? && !priced?
  end

  def price_summary
    return plan_prices if priced?
    return 'Free' if free?

    'TBD'
  end

  def available_units
    held = UserAddOn.holding.where.not(add_on_unit_id: nil).select(:add_on_unit_id)
    add_on_units.active.where.not(id: held).ordered
  end

  # The unit already on a holding stays choosable, even though it is no longer free.
  def selectable_units(user_add_on = nil)
    units = available_units.to_a
    current = user_add_on&.add_on_unit
    units.unshift(current) if current && units.exclude?(current)
    units
  end

  def holder_count
    user_add_ons.holding.count
  end

  def complimentary_for?(user)
    # The association may already be loaded from before this request added a group.
    ApplicationRecord.uncached do
      complimentary_groups.reload.any? { |group| group.effective_members.exists?(user.id) }
    end
  end

  # Checked plans arrive with a blank hidden field. Build the joins here so an invalid
  # plan is a validation error on save, rather than the association writer raising.
  def membership_plan_ids=(ids)
    wanted = Array(ids).compact_blank.map(&:to_i).uniq
    add_on_plans.each { |join| join.mark_for_destruction unless wanted.include?(join.membership_plan_id) }
    kept = add_on_plans.reject(&:marked_for_destruction?).map(&:membership_plan_id)
    (wanted - kept).each { |plan_id| add_on_plans.build(membership_plan_id: plan_id) }
  end

  # Same blank-hidden-field shape as the plans. Saving the add-on writes the joins.
  def complimentary_group_ids=(ids)
    wanted = Array(ids).compact_blank.map(&:to_i).uniq
    add_on_complimentary_groups.each do |join|
      join.mark_for_destruction unless wanted.include?(join.application_group_id)
    end
    kept = add_on_complimentary_groups.reject(&:marked_for_destruction?).map(&:application_group_id)
    (wanted - kept).each { |group_id| add_on_complimentary_groups.build(application_group_id: group_id) }
  end

  private

  def plan_prices
    membership_plans.ordered.map { |plan| plan_price(plan) }.uniq.join(' or ')
  end

  def plan_price(plan)
    "$#{format('%.2f', plan.cost)} / #{plan.billing_label}"
  end

  def supplementary_plans_only
    chosen = add_on_plans.reject(&:marked_for_destruction?).filter_map(&:membership_plan)
    return if chosen.all?(&:supplementary?)

    errors.add(:membership_plans, 'must be supplementary plans')
  end

  def identifier_mode_locked_while_held
    return unless identifier_mode_changed? && user_add_ons.holding.exists?

    errors.add(:identifier_mode, 'cannot change while members hold this add-on')
  end
end
