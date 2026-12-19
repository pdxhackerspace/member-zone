module Recharge
  # Records that a Recharge subscription was cancelled: one payment event, one journal
  # entry, and settle_cancellation! on the member, which owns what the notice does to their
  # standing. WebhookHandler and SubscriptionSynchronizer both delegate here.
  class SubscriptionCancellation
    def self.call(user:, subscription:, source:, logger: Rails.logger)
      new(user, subscription, source, logger).call
    end

    def initialize(user, subscription, source, logger)
      @user = user
      @subscription = subscription
      @source = source
      @logger = logger
    end

    def call
      return skip_standing_change if skip_membership_cancel?

      event_is_new = create_payment_event
      return :superseded if @user.returned_after?(cancelled_at)
      return :already_processed if cancellation_already_processed?

      apply_cancellation(event_is_new)
    end

    private

    # The same notice, delivered again after the member has already left cancelled_member.
    # The nightly tick moves a cancelled member to inactive once their paid-through date
    # passes and leaves the stamp in place; a CANCELLED row still inside the lookback
    # window is not a new cancellation.
    def cancellation_already_processed?
      recorded_at = @user.membership_cancelled_at
      recorded_at.present? && recorded_at >= cancelled_at
    end

    def apply_cancellation(event_is_new)
      old_state = @user.membership_state
      case @user.settle_cancellation!(cancelled_at)
      when :locked then state_locked(old_state)
      when :noted then noted(old_state)
      else
        create_journal_entry(old_state) if event_is_new
        log_cancellation(old_state)
        event_is_new ? :cancelled : :skipped
      end
    end

    def log_cancellation(old_state)
      @logger.info("[Recharge::SubscriptionCancellation] #{@source}: #{@user.display_name} " \
                   "(#{old_state} -> #{@user.membership_state})")
    end

    def noted(old_state)
      @logger.info("[Recharge::SubscriptionCancellation] #{@source}: #{@user.display_name} " \
                   "cancelled at Recharge; recorded against #{old_state}")
      :noted
    end

    # The payment event still stands — the subscription really did end at Recharge — but the
    # member's standing is not the notice's to change, and no journal entry claims otherwise.
    def state_locked(old_state)
      @logger.info("[Recharge::SubscriptionCancellation] #{@source}: #{@user.display_name} " \
                   "cancelled at Recharge; left in #{old_state}")
      :state_locked
    end

    def subscription_id
      @subscription[:recharge_subscription_id] || @subscription['id']
    end

    # An add-on ending is not a dues cancellation. Another live membership subscription
    # means this notice is only one of the member's plans.
    def skip_membership_cancel?
      record = stored_subscription
      return false if record.nil?

      !record.membership_subscription? || other_active_membership?(record)
    end

    # Keep the subscription_cancelled event when another membership plan is still live,
    # so a later reactivation of this same subscription can be recognized as a return.
    # Add-on and ignored products do not file a dues cancellation.
    def skip_standing_change
      create_payment_event if stored_subscription&.membership_subscription?
      :ignored
    end

    def stored_subscription
      id = subscription_id.to_s
      return if id.blank?

      RechargeSubscription.find_by(recharge_id: id)
    end

    def other_active_membership?(record)
      @user.recharge_subscriptions.active.where.not(id: record.id).includes(recharge_product: :entitlements)
           .any?(&:membership_subscription?)
    end

    # When the member cancelled, not when we got around to reading the notice. The payment
    # event and the stamp on the member both date from it, so a webhook and the reconcile
    # that would have caught the same notice later record the same day.
    def cancelled_at
      subscription_cancelled_at || Time.current
    end

    def create_payment_event
      external_id = "recharge-sub-#{subscription_id}-subscription_cancelled"
      return false if PaymentEvent.keep_latest!(occurred_at: cancelled_at, source: 'recharge',
                                                external_id: external_id, event_type: 'subscription_cancelled')

      PaymentEvent.create!(
        user: @user,
        event_type: 'subscription_cancelled',
        source: 'recharge',
        amount: subscription_amount,
        currency: 'USD',
        occurred_at: cancelled_at,
        external_id: external_id,
        details: "Recharge subscription cancelled: #{subscription_title}"
      )
      true
    rescue ActiveRecord::RecordInvalid => e
      @logger.error("[Recharge::SubscriptionCancellation] Failed to create payment event: #{e.message}")
      false
    end

    def create_journal_entry(old_state)
      Journal.create!(
        user: @user,
        action: 'subscription_cancelled',
        changes_json: {
          'subscription_cancelled' => {
            'source' => @source,
            'recharge_subscription_id' => subscription_id,
            'recharge_customer_id' => subscription_customer_id,
            'email' => subscription_email,
            'product_title' => subscription_title,
            'price' => subscription_amount,
            'previous_membership_state' => old_state,
            'new_membership_state' => @user.membership_state,
            'cancellation_reason' => subscription_cancellation_reason,
            'cancelled_at' => subscription_cancelled_at&.iso8601
          }.compact
        },
        changed_at: Time.current,
        highlight: true
      )
    end

    def subscription_amount
      @subscription[:price] || @subscription['price']
    end

    def subscription_title
      @subscription[:product_title] || @subscription['product_title']
    end

    def subscription_email
      @subscription[:email] || @subscription['email']
    end

    def subscription_customer_id
      @subscription[:customer_id] || @subscription['customer_id']&.to_s
    end

    def subscription_cancellation_reason
      @subscription[:cancellation_reason] || @subscription['cancellation_reason']
    end

    def subscription_cancelled_at
      value = @subscription[:cancelled_at] || @subscription['cancelled_at']
      return value if value.is_a?(Time) || value.is_a?(ActiveSupport::TimeWithZone)

      Time.zone.parse(value.to_s) if value.present?
    rescue ArgumentError
      nil
    end
  end
end
