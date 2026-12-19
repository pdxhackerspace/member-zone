module Recharge
  # One charge hash for the daily sync, the webhook, and the issue store.
  # Addresses are redacted the same way subscriptions are.
  class ChargeNormalizer
    ADDRESS_KEYS = %w[billing_address shipping_address].freeze

    def self.call(charge)
      new(charge).call
    end

    def initialize(charge)
      @charge = charge.to_h.deep_stringify_keys
    end

    def call
      identity.merge(customer).merge(failure).merge(raw_attributes: redacted)
    end

    private

    def identity
      {
        recharge_id: @charge['id'].to_s,
        status: @charge['status'],
        amount: amount,
        currency: currency,
        processed_at: parse_time(@charge['processed_at']) || parse_time(@charge['created_at']),
        charge_type: @charge['type'],
        scheduled_at: parse_time(@charge['scheduled_at'])
      }
    end

    def customer
      nested = @charge['customer'] || {}
      billing = @charge['billing_address'].is_a?(Hash) ? @charge['billing_address'] : {}
      {
        customer_id: (nested['id'] || @charge['customer_id']).to_s.presence,
        customer_email: nested['email'] || @charge['email'],
        customer_name: customer_name(nested, billing)
      }
    end

    def customer_name(nested, billing)
      first = nested['first_name'].to_s.presence || billing['first_name'] || @charge['first_name']
      last = nested['last_name'].to_s.presence || billing['last_name'] || @charge['last_name']
      [first, last].compact_blank.join(' ').presence || nested['billing_first_name']
    end

    def failure
      {
        error_type: @charge['error_type'],
        error_message: @charge['error'],
        attempts: attempts,
        retry_date: parse_time(@charge['retry_date']),
        last_attempt_at: parse_time(@charge['last_charge_attempt_date'] || @charge['last_charge_attempt'])
      }
    end

    def attempts
      value = @charge['number_times_tried'] || @charge['charge_attempts']
      value.to_i
    end

    def amount
      @charge.dig('amount', 'amount') || @charge['total_price']
    end

    def currency
      @charge.dig('amount', 'currency') || @charge['currency']
    end

    def redacted
      copy = @charge.deep_dup
      ADDRESS_KEYS.each { |key| copy[key] = 'REDACTED' if copy.key?(key) }
      copy
    end

    def parse_time(value)
      return if value.blank?
      return value.in_time_zone if value.respond_to?(:in_time_zone) && !value.is_a?(String)

      Time.zone.parse(value.to_s)
    rescue ArgumentError
      nil
    end
  end
end
