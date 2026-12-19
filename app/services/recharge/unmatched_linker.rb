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
      raise ArgumentError, 'That Recharge customer is already linked to another member.' if linked_elsewhere?

      @user.update!(recharge_customer_id: @customer_id)
      link_payments
      link_issues
      link_subscriptions
      replay_cancellations unless active_membership_subscription?
      @user
    end

    private

    def linked_elsewhere?
      return true if User.where(recharge_customer_id: @customer_id).where.not(id: @user.id).exists?

      owned_elsewhere?(RechargeSubscription) || owned_elsewhere?(RechargePayment) ||
        owned_elsewhere?(RechargeChargeIssue)
    end

    def owned_elsewhere?(model)
      model.where(customer_id: @customer_id).where.not(user_id: [nil, @user.id]).exists?
    end

    def link_subscriptions
      attachable_subscriptions.find_each { |sub| sub.update!(user: @user) }
    end

    def replay_cancellations
      attachable_subscriptions.find_each { |sub| replay_subscription(sub) }
    end

    def attachable_subscriptions
      RechargeSubscription.where(customer_id: @customer_id, user_id: [nil, @user.id])
    end

    def active_membership_subscription?
      RechargeSubscription.where(customer_id: @customer_id, status: 'ACTIVE')
                          .includes(recharge_product: :entitlements)
                          .any?(&:membership_subscription?)
    end

    def replay_subscription(sub)
      status = sub.status.to_s.upcase
      return unless status.in?(%w[CANCELLED EXPIRED DELETED])

      cancelled_at = cancellation_time(sub)
      return if cancelled_at.blank?

      SubscriptionCancellation.call(user: @user, subscription: cancellation_hash(sub, cancelled_at), source: 'link')
    end

    # Expiry often has no cancelled_at. The Recharge updated_at on the stored payload is
    # the expiry, not the moment we happened to sync the row.
    def cancellation_time(sub)
      return sub.cancelled_at if sub.cancelled_at.present?
      return unless sub.status.to_s.upcase == 'EXPIRED'

      raw = sub.raw_attributes.is_a?(Hash) ? sub.raw_attributes['updated_at'] : nil
      Time.zone.parse(raw.to_s) if raw.present?
    rescue ArgumentError
      nil
    end

    def cancellation_hash(sub, cancelled_at)
      {
        recharge_subscription_id: sub.recharge_id,
        customer_id: sub.customer_id,
        email: @user.email,
        product_title: sub.product_title,
        price: sub.price,
        cancelled_at: cancelled_at,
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
