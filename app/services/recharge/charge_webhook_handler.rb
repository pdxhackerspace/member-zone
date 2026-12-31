module Recharge
  # Charge topics. Each one is the same path the poll uses, so a webhook and the
  # next sync cannot disagree about what a charge means.
  class ChargeWebhookHandler
    SUPPORTED_TOPICS = %w[charge/paid charge/failed charge/max_retries_reached charge/refunded].freeze

    def initialize(topic:, payload:)
      @topic = topic
      @payload = payload
      @charge = payload['charge'] || payload
    end

    def call
      unless SUPPORTED_TOPICS.include?(@topic)
        Rails.logger.info("[Recharge::ChargeWebhookHandler] Ignoring unsupported topic: #{@topic}")
        return { status: 'ignored', reason: "unsupported topic: #{@topic}" }
      end

      attrs = ChargeNormalizer.call(@charge)
      processor = ChargeProcessor.new
      result = processor.call(attrs)
      apply_membership(attrs, processor) if @topic == 'charge/paid'
      journal_max_retries(attrs) if @topic == 'charge/max_retries_reached'
      { status: 'processed', action: @topic.tr('/', '_'), result: result.to_s }
    end

    private

    def apply_membership(attrs, processor)
      payment = RechargePayment.find_by(recharge_id: attrs[:recharge_id])
      return if payment&.user.blank?
      return unless membership_pending?(payment, processor)

      user = payment.user
      updates = user.apply_payment_updates({ time: payment.processed_at, amount: payment.amount }, first_seen: true)
      user.update!(updates) if updates.any?
      user.update_columns(
        recharge_most_recent_payment_date: payment.processed_at,
        recharge_customer_id: attrs[:customer_id].presence || user.recharge_customer_id
      )
    end

    def membership_pending?(payment, processor)
      return true if processor.new_payments_by_user_id[payment.user_id] == payment

      recorded = payment.user.recharge_most_recent_payment_date
      recorded.blank? || (payment.processed_at.present? && recorded < payment.processed_at)
    end

    def journal_max_retries(attrs)
      issue = RechargeChargeIssue.find_by(recharge_id: attrs[:recharge_id])
      return if issue&.user.blank?
      return if max_retries_journaled?(issue)

      Journal.create!(
        user: issue.user,
        action: 'recharge_charge_max_retries',
        changes_json: {
          'recharge_charge_max_retries' => {
            'recharge_id' => issue.recharge_id,
            'attempts' => issue.attempts,
            'error_type' => issue.error_type,
            'next_retry_at' => issue.next_retry_at&.iso8601
          }.compact
        },
        changed_at: Time.current,
        highlight: true
      )
    end

    def max_retries_journaled?(issue)
      Journal.where(user_id: issue.user_id, action: 'recharge_charge_max_retries')
             .exists?(['changes_json @> ?',
                       { recharge_charge_max_retries: { recharge_id: issue.recharge_id } }.to_json])
    end
  end
end
