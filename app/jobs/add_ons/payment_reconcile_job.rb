module AddOns
  class PaymentReconcileJob < ApplicationJob
    queue_as :default

    def perform
      User.where(id: PaymentReconciler.affected_user_ids).find_each do |user|
        PaymentReconciler.call(user)
      end
    end
  end
end
