module Recharge
  # Weekly full read so last_synced_at is meaningful for every stored subscription.
  # Does not change membership standing.
  class SubscriptionFullSyncJob < ApplicationJob
    queue_as :default

    def perform
      return unless RechargeConfig.enabled?

      started_at = Time.current
      subscriptions = Client.new.all_subscriptions
      touched_user_ids = Set.new
      subscriptions.each do |sub|
        SubscriptionStore.upsert(sub, reconcile: false, touched_user_ids: touched_user_ids)
      end
      mark_missing_deleted(subscriptions, started_at)
      touched_user_ids.compact.uniq.each { |user_id| AddOns::PaymentReconciler.call(User.find_by(id: user_id)) }
      Rails.logger.info("[Recharge::SubscriptionFullSyncJob] Stored #{subscriptions.size} subscriptions")
    end

    private

    # A successful full read is the only time a missing row can be treated as gone.
    # Membership standing is left alone; the audit reports the deleted row.
    def mark_missing_deleted(subscriptions, started_at)
      seen = subscriptions.to_set { |sub| sub[:recharge_subscription_id].to_s }
      RechargeSubscription.where(status: %w[ACTIVE PAUSED]).find_each do |record|
        next if seen.include?(record.recharge_id)
        next if record.last_synced_at.present? && record.last_synced_at >= started_at

        record.update!(status: 'DELETED', last_synced_at: Time.current)
      end
    end
  end
end
