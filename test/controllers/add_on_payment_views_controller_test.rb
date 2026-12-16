require 'test_helper'
require_relative '../support/add_on_payment_helper'

class AddOnPaymentViewsControllerTest < ActionDispatch::IntegrationTest
  include AddOnPaymentHelper

  setup do
    @original_local_auth_enabled = Rails.application.config.x.local_auth.enabled
    Rails.application.config.x.local_auth.enabled = true
  end

  teardown do
    Rails.application.config.x.local_auth.enabled = @original_local_auth_enabled
  end

  test 'the list filters by payment and the csv names it' do
    sign_in_as_admin
    user_add_ons(:shelf_active).update_columns(payment_status: 'lapsed')

    get user_add_ons_path(payment_status: 'lapsed')

    assert_response :success
    assert_includes response.body, 'Shelf'
    assert_includes response.body, 'Payment stopped'
    assert_not_includes response.body, 'B-12'

    get export_user_add_ons_path(payment_status: 'lapsed')

    assert_includes response.body, 'Payment'
    assert_includes response.body, 'Lapsed'
    assert_not_includes response.body, 'Example User Two'
  end

  test 'recheck applies the subscription to that member' do
    sign_in_as_admin
    product = map_shelf
    subscribe(users(:one), product)

    post recheck_payment_user_add_on_path(user_add_ons(:shelf_active))

    assert_redirected_to user_add_ons_path
    assert_predicate user_add_ons(:shelf_active).reload, :payment_paid?
  end

  test 'linking a subscription by email sets a blank customer id and pays the add-on' do
    sign_in_as_admin
    product = map_shelf
    subscription = subscribe(nil, product, customer_id: 'cust-link')

    post link_recharge_subscription_path(subscription), params: { email: 'user1@example.com' }

    assert_equal users(:one), subscription.reload.user
    assert_equal 'cust-link', users(:one).reload.recharge_customer_id
    assert_predicate user_add_ons(:shelf_active).reload, :payment_paid?
  end

  test 'linking does not replace a customer id the member already has' do
    sign_in_as_admin
    users(:two).update!(recharge_customer_id: 'keep-me')
    subscription = subscribe(nil, map_shelf, customer_id: 'other-cust')

    post link_recharge_subscription_path(subscription), params: { email: 'user2@example.com' }

    assert_equal users(:two), subscription.reload.user
    assert_equal 'keep-me', users(:two).reload.recharge_customer_id
  end

  test 'an unknown email does not link the subscription' do
    sign_in_as_admin
    subscription = subscribe(nil, map_shelf, customer_id: 'cust-x')

    post link_recharge_subscription_path(subscription), params: { email: 'nobody@example.com' }

    assert_nil subscription.reload.user_id
    assert_equal 'No member has that email.', flash[:alert]
  end

  test 'impersonating a member who cannot assign cannot link a subscription' do
    sign_in_as_admin
    post impersonate_user_path(users(:one).id)
    subscription = subscribe(nil, map_shelf)

    post link_recharge_subscription_path(subscription), params: { email: 'user2@example.com' }

    assert_response :redirect
    assert_nil subscription.reload.user_id
  end

  test 'impersonating a member who can assign can link a subscription' do
    grant_privileges(users(:one), 'add_ons.assign')
    sign_in_as_admin
    post impersonate_user_path(users(:one).id)
    subscription = subscribe(nil, map_shelf, customer_id: 'cust-imp')

    post link_recharge_subscription_path(subscription), params: { email: 'user2@example.com' }

    assert_equal users(:two), subscription.reload.user
  end

  test 'paying with nothing claimed and unlinked subscriptions are on the list' do
    sign_in_as_admin
    users(:two).update_columns(unclaimed_add_on_payments_count: 1)
    product = map_shelf
    product.update!(product_title: 'Unlinked shelf')
    subscribe(nil, product)

    get user_add_ons_path

    assert_select '#paying-nothing-claimed', text: /Example User Two/
    assert_select '#unlinked-subscriptions', text: /Unlinked shelf/
  end

  test 'a member sees paid, needed, and stopped, and a claim prompt' do
    member = sign_in_as_plain_member
    paid = hold_shelf(member)
    paid.update_columns(payment_status: 'paid')
    membership_plans(:supplementary_storage).update!(payment_link: 'https://pay.example/shelf')

    get member_add_on_path(paid)
    assert_includes response.body, 'Paid via Shopify'
    assert_select 'a', text: /Pay/, count: 0

    needed = hold_shelf(member, created_at: 1.hour.from_now)
    needed.update_columns(payment_status: 'unpaid')
    get member_add_on_path(needed)
    assert_includes response.body, 'Payment needed'
    assert_select 'a', text: /Pay/

    stopped = hold_shelf(member, created_at: 2.hours.from_now)
    stopped.update_columns(payment_status: 'lapsed')
    get member_add_on_path(stopped)
    assert_includes response.body, 'Payment stopped'

    member.update_columns(unclaimed_add_on_payments_count: 1)
    get user_path(member)
    assert_includes response.body, "You're paying for an add-on you haven't claimed"
  end

  test 'staff see the covering subscription on the member card' do
    sign_in_as_admin
    product = map_shelf
    subscription = subscribe(users(:one), product, price: 25)
    subscription.update!(next_charge_at: Time.zone.parse('2026-09-01'))
    AddOns::PaymentReconciler.call(users(:one))

    get user_path(users(:one))

    assert_includes response.body, 'Paid via Shopify'
    assert_includes response.body, 'Shelf · Monthly'
  end
end
