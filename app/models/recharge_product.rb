class RechargeProduct < ApplicationRecord
  has_many :entitlements, class_name: 'RechargeProductEntitlement', dependent: :destroy
  has_many :add_on_plans, through: :entitlements
  has_many :recharge_subscriptions, dependent: :nullify

  validates :external_product_id, uniqueness: { scope: :external_variant_id }

  scope :unmapped, lambda {
    where(includes_membership: false, ignored: false).where.missing(:entitlements)
  }

  def self.ordered_for_review
    includes(:entitlements).sort_by { |product| [product.unmapped? ? 0 : 1, product.label] }
  end

  def unmapped?
    !includes_membership? && !ignored? && entitlements.empty?
  end

  def label
    [product_title, variant_title].compact_blank.join(' · ').presence || 'Untitled product'
  end
end
