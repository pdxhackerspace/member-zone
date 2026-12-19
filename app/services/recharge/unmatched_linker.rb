module Recharge
  # Attach an unmatched Recharge customer to a member, then re-run the handling
  # those records would have received if the match had existed at the time.
  class UnmatchedLinker
    def self.call(user:, customer_id:)
      new(user, customer_id).call
    end

    def initialize(user, customer_id)
      @user = user
      @customer_id = customer_id.to_s
    end

    def call
      raise ArgumentError, 'customer_id is required' if @customer_id.blank?

      @user.update!(recharge_customer_id: @customer_id)
      link_subscriptions
      link_issues
      link_payments
      @user
    end

    private

    def link_subscriptions
      RechargeSubscription.where(customer_id: @customer_id).find_each do |sub|
        sub.update!(user: @user)
        replay_subscription(sub)
      end
    end

    def replay_subscription(sub)
      status = sub.status.to_s.upcase
      return unless status.in?(%w[CANCELLED EXPIRED DELETED])

      SubscriptionCancellation.call(user: @user, subscription: cancellation_hash(sub), source: 'link')
    end

    def cancellation_hash(sub)
      {
        recharge_subscription_id: sub.recharge_id,
        customer_id: sub.customer_id,
        email: @user.email,
        product_title: sub.product_title,
        price: sub.price,
        cancelled_at: sub.cancelled_at || sub.last_synced_at || Time.current,
        cancellation_reason: sub.raw_attributes.is_a?(Hash) ? sub.raw_attributes['cancellation_reason'] : nil
      }
    end

    def link_issues
      RechargeChargeIssue.where(customer_id: @customer_id, user_id: nil).find_each do |issue|
        issue.update!(user: @user)
      end
    end

    def link_payments
      RechargePayment.where(customer_id: @customer_id, user_id: nil, dont_link: false).find_each do |payment|
        payment.update!(user: @user)
      end
    end
  end
end
