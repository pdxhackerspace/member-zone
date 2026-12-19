module Recharge
  # A refund is recorded and flagged. Membership standing is left for an admin to decide.
  class ChargeRefund
    REFUND_STATUSES = %w[REFUNDED PARTIALLY_REFUNDED].freeze

    def self.call(attrs)
      new(attrs).call
    end

    def initialize(attrs)
      @attrs = attrs.to_h.symbolize_keys
    end

    def call
      payment = RechargePayment.find_by(recharge_id: @attrs[:recharge_id].to_s)
      return :skipped if payment.nil?

      status = @attrs[:status].to_s.upcase
      payment.update!(status: status, last_synced_at: Time.current)
      created = file_event(payment)
      journal(payment) if created
      created ? :refunded : :already_processed
    end

    private

    def file_event(payment)
      external_id = "recharge-charge-#{payment.recharge_id}-refund"
      return false if PaymentEvent.keep_latest!(occurred_at: occurred_at(payment), source: 'recharge',
                                                external_id: external_id, event_type: 'refund')

      PaymentEvent.create!(
        user: payment.user,
        event_type: 'refund',
        source: 'recharge',
        amount: payment.amount,
        currency: payment.currency || 'USD',
        occurred_at: occurred_at(payment),
        external_id: external_id,
        details: "Recharge refund of #{payment.recharge_id}",
        recharge_payment: payment
      )
      true
    rescue ActiveRecord::RecordInvalid => e
      Rails.logger.error("[Recharge::ChargeRefund] Failed to create payment event: #{e.message}")
      false
    end

    def journal(payment)
      return if payment.user.blank?

      Journal.create!(
        user: payment.user,
        action: 'recharge_refund',
        changes_json: {
          'recharge_refund' => {
            'recharge_id' => payment.recharge_id,
            'status' => payment.status,
            'amount' => payment.amount,
            'currency' => payment.currency
          }
        },
        changed_at: Time.current,
        highlight: true
      )
    end

    def occurred_at(payment)
      @attrs[:processed_at] || payment.processed_at || Time.current
    end
  end
end
