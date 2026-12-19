require 'test_helper'

module Recharge
  class ChargeRefundTest < ActiveSupport::TestCase
    setup do
      @user = User.create!(
        authentik_id: "refund-#{SecureRandom.hex(4)}",
        full_name: 'Refund Member',
        email: "refund-#{SecureRandom.hex(4)}@example.com",
        payment_type: 'recharge',
        membership_state: 'current_member'
      )
      @payment = RechargePayment.create!(
        recharge_id: "ch-ref-#{SecureRandom.hex(4)}",
        status: 'SUCCESS',
        amount: 40,
        currency: 'USD',
        processed_at: 1.day.ago,
        user: @user
      )
    end

    test 'a refund updates status and files one event on repeat runs' do
      attrs = { recharge_id: @payment.recharge_id, status: 'REFUNDED', processed_at: Time.current }

      assert_equal :refunded, ChargeRefund.call(attrs)
      assert_equal :already_processed, ChargeRefund.call(attrs)

      assert_equal 'REFUNDED', @payment.reload.status
      refund_events = PaymentEvent.where(event_type: 'refund',
                                         external_id: "recharge-charge-#{@payment.recharge_id}-refund")
      assert_equal 1, refund_events.count
      assert_equal 'current_member', @user.reload.membership_state
      assert @user.journals.exists?(action: 'recharge_refund')
    end
  end
end
