require 'test_helper'

class MembershipCancellationsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @member = users(:one)
    @member.update!(dues_due_at: 20.days.from_now, payment_type: 'recharge')
    @token = @member.generate_token_for(:membership_cancellation)
  end

  test 'opening the link explains the effect and does not cancel' do
    get membership_cancellation_path(@token)

    assert_response :success
    assert_select 'button', "I've cancelled my membership"
    assert_match 'does not cancel your payments', response.body
    assert_equal 'current_member', @member.reload.membership_state
  end

  test 'confirming from the email marks the membership cancelled' do
    post membership_cancellation_path(@token)

    assert_redirected_to membership_cancellation_path(@token)
    assert_equal 'cancelled_member', @member.reload.membership_state
    follow_redirect!
    assert_match 'already recorded', response.body
  end

  test 'an unknown token and an expired token show the same page' do
    get membership_cancellation_path('not-a-token')

    assert_response :not_found
    assert_match 'no longer works', response.body

    travel User::MEMBERSHIP_CANCELLATION_LINK_TTL + 1.day do
      get membership_cancellation_path(@token)
    end

    assert_response :not_found
    assert_match 'no longer works', response.body
    assert_equal 'current_member', @member.reload.membership_state
  end

  test 'a payment recorded after the email was sent stops the link' do
    @member.update_columns(last_payment_date: Date.current)

    get membership_cancellation_path(@token)

    assert_response :not_found
    assert_equal 'current_member', @member.reload.membership_state
  end

  test 'linking an older paypal payment and its siblings leaves the link working' do
    @member.update_columns(last_payment_date: Date.current)
    token = @member.generate_token_for(:membership_cancellation)
    payer_id = "PAYER-#{SecureRandom.hex(4)}"
    older = PaypalPayment.create!(
      paypal_id: "PP-OLD-#{SecureRandom.hex(4)}", payer_id: payer_id, transaction_time: 40.days.ago,
      amount: 40, currency: 'USD', status: 'Completed'
    )
    sibling = PaypalPayment.create!(
      paypal_id: "PP-SIB-#{SecureRandom.hex(4)}", payer_id: payer_id, transaction_time: 20.days.ago,
      amount: 40, currency: 'USD', status: 'Completed'
    )

    older.update!(user: @member)

    assert_equal @member.id, sibling.reload.user_id
    assert_equal Date.current, @member.reload.last_payment_on
    get membership_cancellation_path(token)
    assert_response :success
  end

  test 'a newer sibling attached with an older paypal payment stops the link' do
    @member.update_columns(last_payment_date: Date.current)
    token = @member.generate_token_for(:membership_cancellation)
    payer_id = "PAYER-#{SecureRandom.hex(4)}"
    older = PaypalPayment.create!(
      paypal_id: "PP-OLD-#{SecureRandom.hex(4)}", payer_id: payer_id, transaction_time: 40.days.ago,
      amount: 40, currency: 'USD', status: 'Completed'
    )
    PaypalPayment.create!(
      paypal_id: "PP-NEW-#{SecureRandom.hex(4)}", payer_id: payer_id, transaction_time: Time.current,
      amount: 40, currency: 'USD', status: 'Completed'
    )

    older.update!(user: @member)

    assert_equal Date.current, @member.reload.last_payment_on
    get membership_cancellation_path(token)
    assert_response :not_found
  end

  test 'a payment that does not move the last payment date stops the link' do
    @member.update_columns(last_payment_date: Date.current)
    token = @member.generate_token_for(:membership_cancellation)
    @member.paypal_payments.create!(
      paypal_id: "PP-#{SecureRandom.hex(4)}", transaction_time: Time.current,
      amount: 40, currency: 'USD', status: 'Completed'
    )
    assert_equal Date.current, @member.reload.last_payment_on

    get membership_cancellation_path(token)

    assert_response :not_found
    assert_equal 'current_member', @member.membership_state
  end

  test 'a signed-in member marks their own membership cancelled' do
    member = with_local_auth { sign_in_as_plain_member }
    member.update_columns(dues_due_at: 20.days.from_now, payment_type: 'recharge', membership_state: 'current_member')

    get user_path(member)

    assert_response :success
    assert_match 'Mark my membership as cancelled', response.body

    post cancel_my_membership_path

    assert_redirected_to user_path(member)
    assert_equal 'cancelled_member', member.reload.membership_state
  end

  test 'the profile button is absent once the membership cannot be cancelled' do
    member = with_local_auth { sign_in_as_plain_member }
    member.update_columns(membership_state: 'banned_member')

    get user_path(member)

    assert_response :success
    assert_no_match 'Mark my membership as cancelled', response.body
  end

  test 'an administrator impersonating a member cancels that member' do
    admin = with_local_auth { sign_in_as_admin }
    post impersonate_user_path(@member)
    post cancel_my_membership_path

    assert_equal 'cancelled_member', @member.reload.membership_state
    journal = Journal.find_by!(user: @member, action: 'membership_self_cancelled')
    assert_equal admin, journal.actor_user
    assert_equal @member.display_name, journal.acting_as_name
  end

  test 'the email link does not record impersonation when an administrator is signed in' do
    token = @member.generate_token_for(:membership_cancellation)
    with_local_auth { sign_in_as_admin }
    post impersonate_user_path(users(:two))

    post membership_cancellation_path(token: token)

    journal = Journal.find_by!(user: @member, action: 'membership_self_cancelled')
    assert_equal @member, journal.actor_user
    assert_not journal.recorded_while_impersonating?
  end

  test 'a recorded cancellation with a past paid-through date does not promise future access' do
    @member.update_columns(
      membership_state: 'cancelled_member',
      membership_cancelled_at: 1.day.ago,
      dues_due_at: 10.days.ago
    )
    token = @member.generate_token_for(:membership_cancellation)

    get membership_cancellation_path(token: token)

    assert_response :success
    assert_match 'Your access has ended', response.body
    assert_no_match 'You keep access until', response.body
  end
end
