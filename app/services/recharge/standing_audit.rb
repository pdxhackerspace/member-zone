module Recharge
  # Read-only. Asks whether each Recharge-backed membership still has a healthy
  # subscription. Findings are for admins; this never moves a member.
  class StandingAudit
    STALE_AFTER = 8.days
    NEXT_CHARGE_GRACE = 3.days

    Finding = Struct.new(:kind, :user, :evidence, keyword_init: true)

    def self.call
      new.call
    end

    def self.no_active_subscription_count
      new.paying_without_subscription.size
    end

    def call
      paying_without_subscription + stale_next_charge + failing_active + unseen_subscriptions
    end

    def paying_without_subscription
      recharge_paying_members.filter_map do |user|
        next if user.recharge_subscriptions.active.exists?

        Finding.new(kind: :no_active_subscription, user: user,
                    evidence: { payment_type: user.payment_type,
                                state: user.effective_membership_state })
      end
    end

    private

    def stale_next_charge
      RechargeSubscription.active.includes(:user).filter_map do |sub|
        next unless stale_charge?(sub)

        Finding.new(kind: :stale_next_charge, user: sub.user,
                    evidence: { recharge_id: sub.recharge_id, next_charge_at: sub.next_charge_at })
      end
    end

    def failing_active
      RechargeSubscription.active.includes(:user).filter_map do |sub|
        issue = unresolved_issue_for(sub)
        next if issue.nil?

        Finding.new(kind: :active_but_failing, user: sub.user || issue.user,
                    evidence: { recharge_id: sub.recharge_id, issue_id: issue.recharge_id,
                                error_type: issue.error_type })
      end
    end

    def unseen_subscriptions
      RechargeSubscription.active.where('last_synced_at IS NULL OR last_synced_at < ?', STALE_AFTER.ago)
                          .includes(:user).map do |sub|
        Finding.new(kind: :unseen_subscription, user: sub.user,
                    evidence: { recharge_id: sub.recharge_id, last_synced_at: sub.last_synced_at })
      end
    end

    def recharge_paying_members
      User.where(payment_type: 'recharge', service_account: false).find_each.select do |user|
        user.effective_membership_state.in?(MembershipState::PAYING_STATES)
      end
    end

    def stale_charge?(sub)
      sub.next_charge_at.nil? || sub.next_charge_at < NEXT_CHARGE_GRACE.ago
    end

    def unresolved_issue_for(sub)
      scope = RechargeChargeIssue.failing
      return scope.find_by(user_id: sub.user_id) if sub.user_id.present?

      scope.find_by(customer_id: sub.customer_id) if sub.customer_id.present?
    end
  end
end
