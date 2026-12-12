require 'test_helper'
require_relative '../../support/add_on_payment_helper'

module Recharge
  class SubscriptionStoreTest < ActiveSupport::TestCase
    include AddOnPaymentHelper

    test 'links by recharge customer id and does not overwrite it' do
      users(:one).update!(recharge_customer_id: 'cust-1')

      record = SubscriptionStore.upsert(payload(email: 'user2@example.com'))

      assert_equal users(:one), record.user
      assert_equal 'cust-1', users(:one).reload.recharge_customer_id
    end

    test 'links by email when the customer id matches nobody' do
      record = SubscriptionStore.upsert(payload(customer_id: 'cust-new'))

      assert_equal users(:one), record.user
      assert_nil users(:one).reload.recharge_customer_id
    end

    test 'keeps a manual member link when automatic linking finds nobody' do
      record = SubscriptionStore.upsert(payload(customer_id: 'cust-new', email: 'nobody@example.com'))
      record.update!(user: users(:two))
      users(:two).update!(recharge_customer_id: 'cust-other')

      SubscriptionStore.upsert(payload(customer_id: 'cust-new', email: 'nobody@example.com'))

      assert_equal users(:two), record.reload.user
    end

    test 'creates the product and refreshes its price without reconciling a price-only change' do
      SubscriptionStore.upsert(payload)
      product = RechargeProduct.find_by!(external_product_id: 'prod-1', external_variant_id: 'var-1')
      assert_equal 25, product.last_seen_price

      calls = 0
      original = AddOns::PaymentReconciler.method(:call)
      AddOns::PaymentReconciler.define_singleton_method(:call) { |*_args, **_kwargs| calls += 1 }
      SubscriptionStore.upsert(payload(price: '30.00'))
    ensure
      AddOns::PaymentReconciler.define_singleton_method(:call, original) if original

      assert_equal 0, calls
      assert_equal 30, product.reload.last_seen_price
      assert_equal 'SHELF', product.sku
    end

    test 'stores a subscription with no product when both ids are blank' do
      record = SubscriptionStore.upsert(payload(external_product_id: nil, external_variant_id: nil))

      assert_nil record.recharge_product_id
      assert_equal 0, RechargeProduct.count
    end

    test 'reconciles when status changes and when the member changes' do
      product = map_shelf(product_id: 'prod-1', variant_id: 'var-1')
      SubscriptionStore.upsert(payload)
      assert_predicate user_add_ons(:shelf_active).reload, :payment_paid?
      assert_equal product, RechargeSubscription.find_by!(recharge_id: 'sub-1').recharge_product

      SubscriptionStore.upsert(payload(status: 'CANCELLED'))

      assert_predicate user_add_ons(:shelf_active).reload, :payment_lapsed?
      assert_predicate user_add_ons(:locker_active).reload, :payment_not_tracked?
    end

    test 'a webhook with no product ids stores the subscription and leaves membership alone' do
      user = users(:one)
      state = user.membership_state
      payload = { 'subscription' => { 'id' => 8801, 'email' => user.email, 'price' => '40.00',
                                      'product_title' => 'Membership', 'status' => 'ACTIVE',
                                      'created_at' => Time.current.iso8601 } }

      WebhookHandler.new(topic: 'subscription/created', payload: payload).call

      stored = RechargeSubscription.find_by!(recharge_id: '8801')
      assert_equal user, stored.user
      assert_nil stored.recharge_product_id
      assert_equal state, user.reload.membership_state
    end

    private

    def payload(overrides = {})
      {
        recharge_subscription_id: 'sub-1', customer_id: 'cust-1', email: 'user1@example.com',
        status: 'ACTIVE', price: '25.00', quantity: 1, product_title: 'Shelf', variant_title: 'Monthly',
        sku: 'SHELF', external_product_id: 'prod-1', external_variant_id: 'var-1',
        raw_attributes: { 'id' => 'sub-1' }
      }.merge(overrides)
    end
  end
end
