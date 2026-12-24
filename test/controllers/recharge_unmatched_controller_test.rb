require 'test_helper'

class RechargeUnmatchedControllerTest < ActionDispatch::IntegrationTest
  setup do
    @original_local_auth_enabled = Rails.application.config.x.local_auth.enabled
    Rails.application.config.x.local_auth.enabled = true
    sign_in_as_admin
    @user = users(:one)
    @subscription = RechargeSubscription.create!(
      recharge_id: "unmatched-#{SecureRandom.hex(4)}",
      status: 'CANCELLED',
      customer_id: "cust-#{SecureRandom.hex(4)}",
      product_title: 'Membership',
      cancelled_at: 1.day.ago
    )
  end

  teardown do
    Rails.application.config.x.local_auth.enabled = @original_local_auth_enabled
  end

  test 'lists unmatched subscriptions' do
    get recharge_unmatched_path

    assert_response :success
    assert_match @subscription.customer_id, response.body
  end

  test 'linking sets the customer id and attaches the subscription' do
    post link_recharge_unmatched_path, params: { subscription_id: @subscription.id, email: @user.email }

    assert_redirected_to recharge_unmatched_path
    assert_equal @subscription.customer_id, @user.reload.recharge_customer_id
    assert_equal @user.id, @subscription.reload.user_id
  end

  test 'lists a matched charge that hit max retries' do
    issue = RechargeChargeIssue.create!(recharge_id: "max-#{SecureRandom.hex(4)}", user: @user,
                                        customer_id: 'cust-max', status: 'ERROR',
                                        error_type: 'CLOSED_MAX_RETRIES_REACHED', attempts: 4)

    get recharge_unmatched_path

    assert_response :success
    assert_match issue.recharge_id, response.body
  end
end
