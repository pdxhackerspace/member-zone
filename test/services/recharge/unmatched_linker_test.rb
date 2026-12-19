require 'test_helper'

module Recharge
  class UnmatchedLinkerTest < ActiveSupport::TestCase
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
