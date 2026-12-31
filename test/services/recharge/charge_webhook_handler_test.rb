require 'test_helper'

module Recharge
  class ChargeWebhookHandlerTest < ActiveSupport::TestCase
    setup do
      @user = User.create!(
        authentik_id: "charge-hook-#{SecureRandom.hex(4)}",
        full_name: 'Charge Hook Member',
        email: "charge-hook-#{SecureRandom.hex(4)}@example.com",
        payment_type: 'recharge',
        membership_state: 'inactive_member',
        membership_plan: membership_plans(:monthly_standard),
        recharge_customer_id: "cust-#{SecureRandom.hex(4)}"
      )
      @user.update_columns(membership_state_entered_at: 20.days.ago)
    end

    test 'charge/paid stores the payment and applies membership' do
      recharge_id = "paid-#{SecureRandom.hex(4)}"
      handle('charge/paid', charge_payload(recharge_id, 'SUCCESS'))

      assert RechargePayment.exists?(recharge_id: recharge_id, user_id: @user.id)
      assert_equal 'current_member', @user.reload.membership_state
    end

    test 'charge/failed stores an issue and no payment' do
      recharge_id = "fail-#{SecureRandom.hex(4)}"
      handle('charge/failed', charge_payload(recharge_id, 'ERROR'))

      assert RechargeChargeIssue.exists?(recharge_id: recharge_id)
      assert_not RechargePayment.exists?(recharge_id: recharge_id)
    end

    test 'charge/max_retries_reached stores the issue and journals once' do
      recharge_id = "max-#{SecureRandom.hex(4)}"
      payload = charge_payload(recharge_id, 'ERROR').merge('error_type' => 'CLOSED_MAX_RETRIES_REACHED')

      handle('charge/max_retries_reached', payload)
      handle('charge/max_retries_reached', payload)

      assert_equal 1, @user.journals.where(action: 'recharge_charge_max_retries').count
    end

    test 'charge/refunded stores a missed charge and records the refund without changing standing' do
      recharge_id = "ref-missed-#{SecureRandom.hex(4)}"
      handle('charge/refunded', charge_payload(recharge_id, 'REFUNDED'))

      payment = RechargePayment.find_by!(recharge_id: recharge_id)
      assert_equal 'REFUNDED', payment.status
      assert_equal @user.id, payment.user_id
      assert_equal 'inactive_member', @user.reload.membership_state
      assert_not PaymentEvent.exists?(source: 'recharge', external_id: recharge_id, event_type: 'payment')
    end

    test 'charge/refunded records the refund without changing standing' do
      recharge_id = "ref-#{SecureRandom.hex(4)}"
      RechargePayment.create!(recharge_id: recharge_id, status: 'SUCCESS', amount: 40, currency: 'USD',
                              processed_at: 1.day.ago, user: @user)
      @user.update_columns(membership_state: 'current_member')

      handle('charge/refunded', charge_payload(recharge_id, 'REFUNDED'))

      assert_equal 'REFUNDED', RechargePayment.find_by!(recharge_id: recharge_id).status
      assert_equal 'current_member', @user.reload.membership_state
    end

    test 'a paid webhook and a later poll of the same charge stay idempotent' do
      recharge_id = "both-#{SecureRandom.hex(4)}"
      handle('charge/paid', charge_payload(recharge_id, 'SUCCESS'))
      ChargeProcessor.new.call(ChargeNormalizer.call(charge_payload(recharge_id, 'SUCCESS')))

      assert_equal 1, RechargePayment.where(recharge_id: recharge_id).count
      assert_equal 1, PaymentEvent.where(source: 'recharge', external_id: recharge_id, event_type: 'payment').count
    end

    private

    def handle(topic, charge)
      ChargeWebhookHandler.new(topic: topic, payload: { 'charge' => charge }).call
    end

    def charge_payload(recharge_id, status)
      {
        'id' => recharge_id,
        'status' => status,
        'total_price' => '40.00',
        'currency' => 'USD',
        'processed_at' => Time.current.iso8601,
        'type' => 'recurring',
        'customer_id' => @user.recharge_customer_id,
        'email' => @user.email,
        'first_name' => 'Charge',
        'last_name' => 'Hook'
      }
    end
  end
end
