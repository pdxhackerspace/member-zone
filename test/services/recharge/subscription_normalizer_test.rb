require 'test_helper'

module Recharge
  class SubscriptionNormalizerTest < ActiveSupport::TestCase
    test 'normalizes either product id shape and redacts addresses' do
      normalized = SubscriptionNormalizer.call(
        'id' => 91,
        'customer_id' => 7,
        'email' => 'user1@example.com',
        'status' => 'active',
        'price' => '25.00',
        'quantity' => 2,
        'product_title' => 'Shelf',
        'variant_title' => 'Monthly',
        'sku' => 'SHELF',
        'shopify_product_id' => '333',
        'shopify_variant_id' => '444',
        'next_charge_scheduled_at' => '2026-06-01T00:00:00Z',
        'billing_address' => { 'address1' => '1 Secret St' },
        'shipping_address' => { 'address1' => '2 Secret St' }
      )

      assert_equal '91', normalized[:recharge_subscription_id]
      assert_equal '7', normalized[:customer_id]
      assert_equal '333', normalized[:external_product_id]
      assert_equal '444', normalized[:external_variant_id]
      assert_equal 2, normalized[:quantity]
      assert_equal Time.zone.parse('2026-06-01T00:00:00Z'), normalized[:next_charge_at]
      assert_equal 'REDACTED', normalized[:raw_attributes]['billing_address']
      assert_equal 'REDACTED', normalized[:raw_attributes]['shipping_address']
      assert_equal 'active', normalized[:status]
    end

    test 'falls back to next_charge_date and defaults a blank quantity' do
      normalized = SubscriptionNormalizer.call(
        'id' => 92,
        'quantity' => 0,
        'external_product_id' => { 'ecommerce' => '111' },
        'external_variant_id' => { 'ecommerce' => '222' },
        'next_charge_date' => '2026-07-04'
      )

      assert_equal 1, normalized[:quantity]
      assert_equal '111', normalized[:external_product_id]
      assert_equal Date.new(2026, 7, 4), normalized[:next_charge_at].to_date
    end

    test 'the client normalizes through the same helper' do
      client = Client.new(api_key: 'test-key', base_url: 'https://example.test')
      normalized = client.send(:normalize_subscription, 'id' => 93, 'shopify_product_id' => '5', 'status' => 'ACTIVE')

      assert_equal '93', normalized[:recharge_subscription_id]
      assert_equal '5', normalized[:external_product_id]
      assert_equal 'ACTIVE', normalized[:status]
    end
  end
end
