module Recharge
  # Counts the admin dashboard uses for Recharge charge and subscription trouble.
  class DashboardAttention
    Counts = Struct.new(:max_retries, :retrying, :unmatched_subscriptions, :unmatched_issues,
                        :no_subscription, keyword_init: true) do
      def unmatched
        unmatched_subscriptions + unmatched_issues
      end
    end

    def self.call
      new.call
    end

    def call
      Counts.new(
        max_retries: RechargeChargeIssue.max_retries.count,
        retrying: RechargeChargeIssue.retrying.count,
        unmatched_subscriptions: RechargeSubscription.where(user_id: nil).count,
        unmatched_issues: RechargeChargeIssue.unmatched.count,
        no_subscription: no_subscription_count
      )
    end

    private

    def no_subscription_count
      StandingAudit.call.count { |finding| finding.kind == :no_active_subscription }
    end
  end
end
