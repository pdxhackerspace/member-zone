class RechargeSubscription < ApplicationRecord
  belongs_to :user, optional: true
  belongs_to :recharge_product, optional: true
  has_many :user_add_ons, dependent: :nullify

  validates :recharge_id, presence: true, uniqueness: true
  validates :quantity, numericality: { only_integer: true, greater_than: 0 }

  scope :active, -> { where(status: 'ACTIVE') }
  scope :unlinked, -> { active.where(user_id: nil) }
  scope :ordered, -> { order(:product_title, :id) }

  def active?
    status.to_s.casecmp('active').zero?
  end

  def label
    [product_title, variant_title].compact_blank.join(' · ').presence || 'Subscription'
  end
end
