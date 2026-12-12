require 'test_helper'
require_relative '../support/add_on_payment_helper'

class AddOnPaymentsTaskTest < ActiveSupport::TestCase
  include AddOnPaymentHelper

  setup do
    Rails.application.load_tasks
    %w[add_ons:reconcile_payments add_ons:reconcile_payments_preview recharge:import_subscriptions].each do |name|
      Rake::Task[name].reenable
    end
  end

  test 'the preview prints the change and writes nothing' do
    product = map_shelf
    subscribe(users(:one), product)

    output = capture_invoke('add_ons:reconcile_payments_preview')

    assert_includes output, 'Preview only'
    assert_includes output, 'Shelf: not_tracked → paid'
    assert_predicate user_add_ons(:shelf_active).reload, :payment_not_tracked?
  end

  test 'reconcile payments writes what the preview described' do
    product = map_shelf
    subscribe(users(:one), product)

    capture_invoke('add_ons:reconcile_payments')

    assert_predicate user_add_ons(:shelf_active).reload, :payment_paid?
  end

  test 'import subscriptions stores the catalog and does not change membership' do
    user = users(:one)
    state = user.membership_state
    client = Object.new
    client.define_singleton_method(:all_subscriptions) do
      [{
        recharge_subscription_id: 'imported-1', customer_id: 'cust-import', email: user.email,
        status: 'ACTIVE', price: '40.00', quantity: 1, product_title: 'Membership',
        external_product_id: 'mem-1', external_variant_id: 'mem-var', raw_attributes: { 'id' => 'imported-1' }
      }]
    end

    output = nil
    original = Recharge::Client.method(:new)
    Recharge::Client.define_singleton_method(:new) { |*_args, **_kwargs| client }
    output = capture_invoke('recharge:import_subscriptions')
  ensure
    Recharge::Client.define_singleton_method(:new, original) if original

    stored = RechargeSubscription.find_by!(recharge_id: 'imported-1')
    assert_equal user, stored.user
    assert_equal state, user.reload.membership_state
    assert_includes output, 'Storing 1'
    assert RechargeProduct.exists?(external_product_id: 'mem-1', external_variant_id: 'mem-var')
  end

  private

  def capture_invoke(name)
    out, = capture_io { Rake::Task[name].invoke }
    out
  end
end
