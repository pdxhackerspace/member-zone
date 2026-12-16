module Recharge
  # One subscription hash for the synchronizer, the webhook, and the store.
  # Addresses are redacted the same way charges are. The raw payload is kept so a
  # later reading of product ids does not need another API call.
  class SubscriptionNormalizer
    ADDRESS_KEYS = %w[billing_address shipping_address].freeze

    def self.call(sub)
      new(sub).call
    end

    def initialize(sub)
      @sub = sub.to_h.deep_stringify_keys
    end

    def call
      identity.merge(product).merge(schedule).merge(raw_attributes: redacted)
    end

    private

    def identity
      {
        recharge_subscription_id: @sub['id'].to_s,
        customer_id: @sub['customer_id'].to_s.presence,
        email: @sub['email'].presence,
        status: @sub['status'],
        price: @sub['price'],
        quantity: quantity,
        cancellation_reason: @sub['cancellation_reason']
      }
    end

    def product
      ProductRef.extract(@sub).merge(
        product_title: @sub['product_title'],
        variant_title: @sub['variant_title'],
        sku: @sub['sku']
      )
    end

    def schedule
      {
        cancelled_at: parse_time(@sub['cancelled_at']),
        created_at: parse_time(@sub['created_at']),
        updated_at: parse_time(@sub['updated_at']),
        next_charge_at: parse_time(@sub['next_charge_scheduled_at'] || @sub['next_charge_date'])
      }
    end

    def quantity
      value = @sub['quantity'].to_i
      value.positive? ? value : 1
    end

    def redacted
      copy = @sub.deep_dup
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
