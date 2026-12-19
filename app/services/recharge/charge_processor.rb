module Recharge
  # One charge, whether it arrived from the daily sync or a webhook. SUCCESS still
  # becomes a RechargePayment; everything else is stored as an issue or a refund.
  class ChargeProcessor
    include UserNameMatcher

    def initialize(logger: Rails.logger)
      @logger = logger
      @new_payments_by_user_id = {}
    end

    attr_reader :new_payments_by_user_id

    def call(attrs, now: Time.current)
      attrs = attrs.to_h.symbolize_keys
      status = attrs[:status].to_s.upcase
      case status
      when 'SUCCESS'
        save_success(attrs, now)
      when *ChargeRefund::REFUND_STATUSES
        record_refund(attrs, now)
      else
        ChargeIssueStore.upsert(attrs)
        :issue
      end
    rescue ActiveRecord::RecordInvalid => e
      @logger.error("[Recharge::ChargeProcessor] Failed to process charge #{attrs[:recharge_id]}: #{e.message}")
      :failed
    end

    private

    def save_success(attrs, now)
      record = RechargePayment.find_or_initialize_by(recharge_id: attrs[:recharge_id])
      is_new = record.new_record?
      assign_payment(record, attrs, now)
      user_was_linked = record.user_id.present?
      user = match_user(attrs)
      record.user = user
      record.save!
      ChargeIssueStore.resolve(attrs[:recharge_id])
      ChargeIssueStore.resolve_prior_failures(
        user_id: record.user_id, customer_id: attrs[:customer_id], before: record.processed_at,
        subscription_ids: ChargeIssueStore.subscription_ids_for(attrs[:raw_attributes] || record.raw_attributes)
      )
      remember_payment(record, is_new:, previously_linked: user_was_linked)
      file_payment_event(record, attrs) if is_new
      journal_link(user, record) if user && !user_was_linked && record.user_id.present?
      :saved
    end

    # A refund can be the first time we see a charge if the paid notice was missed.
    # Store the payment for the history, then flag the refund. Linking must not apply
    # membership: a refund is an admin decision, not a new payment.
    def record_refund(attrs, now)
      store_missed_payment(attrs, now) unless RechargePayment.exists?(recharge_id: attrs[:recharge_id].to_s)
      ChargeRefund.call(attrs)
    end

    def store_missed_payment(attrs, now)
      record = RechargePayment.new(recharge_id: attrs[:recharge_id])
      assign_payment(record, attrs.merge(status: 'SUCCESS'), now)
      record.save!
      user = match_user(attrs)
      record.update_columns(user_id: user.id) if user
      record.reload
      ChargeIssueStore.resolve(attrs[:recharge_id])
      file_payment_event(record, attrs)
    end

    def assign_payment(record, attrs, now)
      record.assign_attributes(
        status: attrs[:status],
        amount: attrs[:amount],
        currency: attrs[:currency],
        processed_at: attrs[:processed_at],
        charge_type: attrs[:charge_type],
        customer_email: attrs[:customer_email],
        customer_name: attrs[:customer_name],
        raw_attributes: attrs[:raw_attributes],
        last_synced_at: now
      )
    end

    def match_user(attrs)
      find_user_by_customer_id(attrs[:customer_id]) ||
        find_user_by_email(attrs[:customer_email]) ||
        (find_user_by_name(attrs[:customer_name]) if attrs[:customer_name].present?)
    end

    def find_user_by_customer_id(customer_id)
      return if customer_id.blank?

      User.where(recharge_customer_id: customer_id.to_s).first
    end

    def find_user_by_email(email)
      normalized = email.to_s.strip.downcase
      return if normalized.blank?

      User.by_any_email(normalized).first
    end

    def remember_payment(record, is_new:, previously_linked:)
      return if record.user_id.blank?
      return unless is_new || !previously_linked

      newest = @new_payments_by_user_id[record.user_id]
      return if newest&.processed_at.present? && record.processed_at.present? &&
                newest.processed_at >= record.processed_at

      @new_payments_by_user_id[record.user_id] = record
    end

    def file_payment_event(record, attrs)
      PaymentEvent.find_or_create_by!(source: 'recharge', external_id: attrs[:recharge_id],
                                      event_type: 'payment') do |pe|
        pe.user = record.user
        pe.amount = record.amount
        pe.currency = record.currency || 'USD'
        pe.occurred_at = record.processed_at || record.created_at
        pe.details = "Recharge payment from #{record.customer_name || record.customer_email}"
        pe.recharge_payment = record
      end
    rescue ActiveRecord::RecordInvalid => e
      @logger.error("[Recharge::ChargeProcessor] Failed to file payment event #{attrs[:recharge_id]}: #{e.message}")
    end

    def journal_link(user, record)
      Journal.create!(
        user: user,
        actor_user: Current.user,
        action: 'updated',
        changes_json: {
          'recharge_payment_linked' => {
            'from' => nil,
            'to' => {
              'recharge_id' => record.recharge_id,
              'amount' => record.amount,
              'currency' => record.currency,
              'processed_at' => record.processed_at&.iso8601
            }
          }
        },
        changed_at: Time.current
      )
    end
  end
end
