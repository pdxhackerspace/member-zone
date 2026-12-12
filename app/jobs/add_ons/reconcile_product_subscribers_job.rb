module AddOns
  class ReconcileProductSubscribersJob < ApplicationJob
    queue_as :default

    def perform(recharge_product_id)
      product = RechargeProduct.find_by(id: recharge_product_id)
      return if product.nil?

      ids = product.recharge_subscriptions.where.not(user_id: nil).distinct.pluck(:user_id)
      User.where(id: ids).find_each { |user| PaymentReconciler.call(user) }
    end
  end
end
