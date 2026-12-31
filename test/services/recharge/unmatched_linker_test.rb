require 'test_helper'
require_relative '../../support/add_on_payment_helper'

module Recharge
  class UnmatchedLinkerTest < ActiveSupport::TestCase
    include AddOnPaymentHelper

    setup do
      @user = User.create!(
        authentik_id: "link-#{SecureRandom.hex(4)}",
        full_name: 'Link Member',
        email: "link-#{SecureRandom.hex(4)}@example.com",
        payment_type: 'recharge',
        membership_state: 'current_member',
        dues_due_at: 20.days.from_now,
        last_payment_date: 5.days.ago.to_date
      )
    end

    test 'refuses a customer id that already belongs to another member' do
      other = User.create!(authentik_id: "other-#{SecureRandom.hex(4)}", full_name: 'Other Member',
                           email: "other-#{SecureRandom.hex(4)}@example.com", recharge_customer_id: 'cust-taken')
      subscription = RechargeSubscription.create!(recharge_id: "sub-#{SecureRandom.hex(4)}", status: 'ACTIVE',
                                                  customer_id: 'cust-taken', user: other)

      error = assert_raises(ArgumentError) { UnmatchedLinker.call(user: @user, customer_id: 'cust-taken') }

      assert_match(/already linked/, error.message)
      assert_equal other.id, subscription.reload.user_id
      assert_nil @user.reload.recharge_customer_id
    end

    test 'does not cancel a member who still has an active subscription' do
      customer_id = "cust-#{SecureRandom.hex(4)}"
      RechargeSubscription.create!(recharge_id: "old-#{SecureRandom.hex(4)}", status: 'CANCELLED',
                                   customer_id: customer_id, cancelled_at: 10.days.ago)
      RechargeSubscription.create!(recharge_id: "live-#{SecureRandom.hex(4)}", status: 'ACTIVE',
                                   customer_id: customer_id)

      UnmatchedLinker.call(user: @user, customer_id: customer_id)

      assert_equal 'current_member', @user.reload.membership_state
      assert_equal 2, @user.recharge_subscriptions.count
    end

    test 'an active add-on does not block replay of a cancelled membership subscription' do
      customer_id = "cust-#{SecureRandom.hex(4)}"
      RechargeSubscription.create!(recharge_id: "dues-#{SecureRandom.hex(4)}", status: 'CANCELLED',
                                   customer_id: customer_id, cancelled_at: 2.days.ago)
      product = map_shelf
      subscribe(@user, product, status: 'ACTIVE', customer_id: customer_id)
      RechargeSubscription.find_by!(customer_id: customer_id, status: 'ACTIVE').update!(user: nil)

      UnmatchedLinker.call(user: @user, customer_id: customer_id)

      assert_equal 'cancelled_member', @user.reload.membership_state
    end

    test 'linking an expired membership subscription uses the stored Recharge update time' do
      customer_id = "cust-#{SecureRandom.hex(4)}"
      expired_at = 2.days.ago
      RechargeSubscription.create!(recharge_id: "exp-#{SecureRandom.hex(4)}", status: 'EXPIRED',
                                   customer_id: customer_id, raw_attributes: { 'updated_at' => expired_at.iso8601 })

      UnmatchedLinker.call(user: @user, customer_id: customer_id)

      assert_equal 'cancelled_member', @user.reload.membership_state
      assert_equal expired_at.to_i, @user.membership_cancelled_at.to_i
    end

    test 'linking a refunded payment does not apply dues' do
      customer_id = "cust-#{SecureRandom.hex(4)}"
      @user.update_columns(membership_state: 'inactive_member', payment_type: 'recharge')
      payment = RechargePayment.create!(recharge_id: "ref-#{SecureRandom.hex(4)}", status: 'REFUNDED',
                                        amount: 40, currency: 'USD', processed_at: 1.day.ago,
                                        raw_attributes: { 'customer_id' => customer_id })

      UnmatchedLinker.call(user: @user, customer_id: customer_id)

      assert_equal @user.id, payment.reload.user_id
      assert_equal 'inactive_member', @user.reload.membership_state
      assert_not PaymentEvent.exists?(source: 'recharge', external_id: payment.recharge_id, event_type: 'payment')
    end

    test 'linking a refunded payment does not clear a cancellation' do
      customer_id = "cust-#{SecureRandom.hex(4)}"
      cancelled_at = 10.days.ago
      @user.update_columns(membership_state: 'cancelled_member', membership_cancelled_at: cancelled_at,
                           last_payment_date: 20.days.ago.to_date)
      payment = RechargePayment.create!(recharge_id: "ref-#{SecureRandom.hex(4)}", status: 'REFUNDED',
                                        amount: 40, currency: 'USD', processed_at: 1.day.ago,
                                        raw_attributes: { 'customer_id' => customer_id })

      UnmatchedLinker.call(user: @user, customer_id: customer_id)

      assert_equal @user.id, payment.reload.user_id
      assert_equal 'cancelled_member', @user.reload.membership_state
      assert_predicate @user, :cancellation_on_file?
      assert_not PaymentEvent.exists?(source: 'recharge', external_id: payment.recharge_id, event_type: 'payment')
    end

    test 'refuses a customer whose subscription already belongs to another member' do
      other = User.create!(authentik_id: "email-#{SecureRandom.hex(4)}", full_name: 'Email Match',
                           email: "email-#{SecureRandom.hex(4)}@example.com")
      RechargeSubscription.create!(recharge_id: "owned-#{SecureRandom.hex(4)}", status: 'ACTIVE',
                                   customer_id: 'cust-email', user: other)

      error = assert_raises(ArgumentError) { UnmatchedLinker.call(user: @user, customer_id: 'cust-email') }

      assert_match(/already linked/, error.message)
      assert_nil @user.reload.recharge_customer_id
    end

    test 'does not invent a cancellation date when linking' do
      customer_id = "cust-#{SecureRandom.hex(4)}"
      RechargeSubscription.create!(recharge_id: "gone-#{SecureRandom.hex(4)}", status: 'DELETED',
                                   customer_id: customer_id, last_synced_at: Time.current)

      UnmatchedLinker.call(user: @user, customer_id: customer_id)

      assert_equal 'current_member', @user.reload.membership_state
      assert_nil @user.membership_cancelled_at
    end
  end
end
