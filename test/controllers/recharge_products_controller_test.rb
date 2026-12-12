require 'test_helper'
require_relative '../support/add_on_payment_helper'

class RechargeProductsControllerTest < ActionDispatch::IntegrationTest
  include AddOnPaymentHelper

  setup do
    @original_local_auth_enabled = Rails.application.config.x.local_auth.enabled
    Rails.application.config.x.local_auth.enabled = true
  end

  teardown do
    Rails.application.config.x.local_auth.enabled = @original_local_auth_enabled
  end

  test 'mapping a product saves entitlements and rechecks its subscribers' do
    sign_in_as_admin
    product = map_shelf
    product.entitlements.destroy_all

    assert_enqueued_with(job: AddOns::ReconcileProductSubscribersJob, args: [product.id]) do
      patch recharge_product_path(product), params: {
        includes_membership: '1',
        entitlements: { '0' => { add_on_plan_id: add_on_plans(:shelf_storage).id, quantity: '2' } }
      }
    end

    assert_redirected_to recharge_products_path
    product.reload
    assert product.includes_membership?
    assert_equal 2, product.entitlements.sole.quantity
    assert product.reviewed_at.present?
  end

  test 'duplicate plan rows combine into one entitlement' do
    sign_in_as_admin
    product = map_shelf
    plan_id = add_on_plans(:shelf_storage).id

    patch recharge_product_path(product), params: {
      entitlements: {
        '0' => { add_on_plan_id: plan_id, quantity: '1' },
        '1' => { add_on_plan_id: plan_id, quantity: '2' }
      }
    }

    product.reload
    assert_equal 1, product.entitlements.size
    assert_equal 3, product.entitlements.sole.quantity
  end

  test 'ignoring a product drops its entitlements' do
    sign_in_as_admin
    product = map_shelf

    patch recharge_product_path(product), params: {
      ignored: '1',
      includes_membership: '1',
      entitlements: { '0' => { add_on_plan_id: add_on_plans(:shelf_storage).id, quantity: '1' } }
    }

    product.reload
    assert product.ignored?
    assert_not product.includes_membership?
    assert_empty product.entitlements
  end

  test 'a plain member cannot map products' do
    sign_in_as_plain_member

    get recharge_products_path

    assert_response :redirect
  end

  test 'impersonating a member without the privilege cannot map products' do
    sign_in_as_admin
    post impersonate_user_path(users(:one).id)

    get recharge_products_path

    assert_response :redirect
  end

  test 'impersonating a member who can manage products reaches the list' do
    grant_privileges(users(:one), 'add_ons.manage')
    sign_in_as_admin
    post impersonate_user_path(users(:one).id)

    get recharge_products_path

    assert_response :success
    assert_select 'h1', text: 'Shopify products'
  end

  test 'settings names shopify products and counts every unmapped product' do
    sign_in_as_admin
    map_shelf.entitlements.destroy_all

    get settings_path

    assert_response :success
    assert_select "a[href='#{recharge_products_path}']", text: /Shopify products\s+1 need review/
  end
end
