class AddOnPlan < ApplicationRecord
  belongs_to :add_on
  belongs_to :membership_plan

  validates :membership_plan_id, uniqueness: { scope: :add_on_id }
  validate :plan_must_be_supplementary

  private

  def plan_must_be_supplementary
    return if membership_plan.nil? || membership_plan.supplementary?

    errors.add(:membership_plan, 'must be a supplementary plan')
  end
end
