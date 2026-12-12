class RechargeProductEntitlement < ApplicationRecord
  belongs_to :recharge_product
  belongs_to :add_on_plan

  validates :add_on_plan_id, uniqueness: { scope: :recharge_product_id }
  validates :quantity, numericality: { only_integer: true, greater_than: 0 }
end
