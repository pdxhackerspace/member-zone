module Recharge
  class PaymentSynchronizer
    def initialize(client: Client.new, logger: Rails.logger)
      @client = client
      @logger = logger
      @processor = ChargeProcessor.new(logger: logger)
    end

    def call
      raise ArgumentError, 'Recharge integration disabled' unless RechargeConfig.enabled?

      processor = PaymentProcessor.for('recharge')
      start_time = calculate_start_time

      begin
        charges = @client.charges(start_time: start_time)
      rescue StandardError => e
        processor.record_failed_sync!(e.message)
        raise
      end

      now = Time.current
      status_counts = charges.group_by { |c| c[:status] }.transform_values(&:count)
      @logger.info("[Recharge::PaymentSynchronizer] Charge status breakdown: #{status_counts.inspect}")

      stats = Hash.new(0)
      RechargePayment.transaction do
        charges.each { |attrs| stats[@processor.call(attrs, now: now)] += 1 }
      end

      @logger.info(
        "[Recharge::PaymentSynchronizer] Processed #{charges.count} charges: " \
        "#{stats[:saved]} saved, #{stats[:issue]} issues, #{stats[:refunded]} refunds"
      )

      update_user_recharge_fields
      processor.record_successful_sync!(stats[:saved])
      stats[:saved]
    end

    private

    def calculate_start_time
      most_recent_payment = RechargePayment.order(processed_at: :desc).first

      if most_recent_payment.nil? || most_recent_payment.processed_at.nil?
        days = RechargeConfig.settings.transactions_lookback_days
        days = 30 if days <= 0
        return Time.current - days.days
      end

      days_ago = ((Time.current - most_recent_payment.processed_at) / 1.day).ceil
      lookback_days = days_ago + 3

      @logger.info(
        '[Recharge::PaymentSynchronizer] Most recent payment was ' \
        "#{days_ago} days ago, looking back #{lookback_days} days"
      )

      Time.current - lookback_days.days
    end

    def apply_membership_update_from_payment(user, payment)
      updates = user.apply_payment_updates({ time: payment.processed_at, amount: payment.amount }, first_seen: true)
      user.update!(updates) if updates.any?
    end

    def update_user_recharge_fields
      User.joins(:recharge_payments).distinct.find_each do |user|
        most_recent_payment = user.recharge_payments
                                  .where.not(processed_at: nil)
                                  .order(processed_at: :desc)
                                  .first

        next unless most_recent_payment

        customer_id = most_recent_payment.raw_attributes.dig('customer', 'id') ||
                      most_recent_payment.raw_attributes['customer_id'] ||
                      user.recharge_customer_id

        user.update_columns(
          recharge_most_recent_payment_date: most_recent_payment.processed_at,
          recharge_customer_id: customer_id.to_s.presence
        )

        new_payment = @processor.new_payments_by_user_id[user.id]
        next unless new_payment

        apply_membership_update_from_payment(user, new_payment)
      end

      users_without_payments = User.where.missing(:recharge_payments)
                                   .where.missing(:recharge_subscriptions)
                                   .where.missing(:recharge_charge_issues)
                                   .where(
                                     'users.recharge_most_recent_payment_date IS NOT NULL ' \
                                     'OR users.recharge_customer_id IS NOT NULL'
                                   )

      users_without_payments.update_all(
        recharge_most_recent_payment_date: nil,
        recharge_customer_id: nil
      )
    end
  end
end
