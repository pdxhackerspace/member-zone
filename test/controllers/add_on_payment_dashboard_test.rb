require 'test_helper'
require_relative '../support/add_on_payment_helper'

class AddOnPaymentDashboardTest < ActionDispatch::IntegrationTest
  include AddOnPaymentHelper

  setup do
    @original_local_auth_enabled = Rails.application.config.x.local_auth.enabled
    Rails.application.config.x.local_auth.enabled = true
    MembershipSetting.instance.update!(add_on_payment_grace_days: 7)
  end

  teardown do
    Rails.application.config.x.local_auth.enabled = @original_local_auth_enabled
  end

  test 'each payment problem is listed only when its count is above zero' do
    sign_in_as_admin

    get root_path
    assert_response :success
    assert_not_includes response.body, 'stopped being paid'
    assert_not_includes response.body, 'unpaid past the grace period'
    assert_not_includes response.body, "haven't claimed"
    assert_not_includes response.body, 'not mapped'
    assert_not_includes response.body, 'not linked to a member'

    user_add_ons(:shelf_active).update_columns(payment_status: 'lapsed')
    user_add_ons(:cabinet_held).update_columns(payment_status: 'unpaid', payment_status_changed_at: 1.day.ago)
    user_add_ons(:locker_active).update_columns(payment_status: 'unpaid', payment_status_changed_at: 8.days.ago)
    users(:two).update_columns(unclaimed_add_on_payments_count: 2)
    product = map_shelf
    product.entitlements.destroy_all
    subscribe(nil, product)
    subscribe(users(:one), product, status: 'CANCELLED')

    get root_path

    assert_includes response.body, 'add-on stopped being paid'
    assert_includes response.body, 'add-on unpaid past the grace period'
    assert_not_includes response.body, 'add-ons unpaid past the grace period'
    assert_includes response.body, 'paying for an add-on they haven'
    assert_includes response.body, 'Shopify product not mapped'
    assert_includes response.body, 'Shopify subscription not linked to a member'
    assert_includes response.body, CGI.escapeHTML(user_add_ons_path(payment_status: 'lapsed', status: 'active'))
    assert_includes response.body, CGI.escapeHTML(user_add_ons_path(payment_status: 'unpaid', status: 'active'))
    assert_includes response.body, recharge_products_path
  end

  test 'payment items stay hidden without the matching privilege' do
    member = sign_in_as_plain_member
    grant_privileges(member, 'dashboard.admin')
    user_add_ons(:shelf_active).update_columns(payment_status: 'lapsed')
    product = map_shelf
    product.entitlements.destroy_all
    subscribe(nil, product)

    get root_path

    assert_response :success
    assert_not_includes response.body, 'stopped being paid'
    assert_not_includes response.body, 'not mapped'

    grant_privileges(member, 'add_ons.assign')
    get root_path
    assert_includes response.body, 'stopped being paid'
    assert_not_includes response.body, 'not mapped'

    grant_privileges(member, 'add_ons.manage')
    get root_path
    assert_includes response.body, 'not mapped'
  end
end
