module Recharge
  # Weekly full read so last_synced_at is meaningful for every stored subscription.
  # Does not change membership standing.
  class SubscriptionFullSyncJob < ApplicationJob
    queue_as :default

    def perform
      return unless RechargeConfig.enabled?

      subscriptions = Client.new.all_subscriptions
      touched_user_ids = Set.new
      subscriptions.each do |sub|
        SubscriptionStore.upsert(sub, reconcile: false, touched_user_ids: touched_user_ids)
      end
      touched_user_ids.compact.uniq.each { |user_id| AddOns::PaymentReconciler.call(User.find_by(id: user_id)) }
      Rails.logger.info("[Recharge::SubscriptionFullSyncJob] Stored #{subscriptions.size} subscriptions")
    end
  end
end
