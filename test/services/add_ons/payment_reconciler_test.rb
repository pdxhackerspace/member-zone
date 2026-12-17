require 'test_helper'
require_relative '../../support/add_on_payment_helper'

module AddOns
  class PaymentReconcilerTest < ActiveSupport::TestCase
    include AddOnPaymentHelper

    setup do
      @user = users(:one)
      @holding = user_add_ons(:shelf_active)
      @product = map_shelf
    end

    test 'an active subscription pays the oldest holding and leaves everything else untracked' do
      newer = hold_shelf(@user, created_at: 1.day.from_now)
      subscribe(@user, @product, quantity: 1)

      PaymentReconciler.call(@user)

      assert_predicate @holding.reload, :payment_paid?
      assert_predicate newer.reload, :payment_unpaid?
      assert_predicate user_add_ons(:locker_active).reload, :payment_not_tracked?
      assert_predicate @holding, :active?
      assert_equal 'current_member', @user.reload.membership_state
    end

    test 'a complimentary holding does not take a paid slot' do
      @holding.update!(complimentary: true, membership_plan: nil)
      other = hold_shelf(@user, created_at: 1.day.from_now)
      subscribe(@user, @product, quantity: 1)

      PaymentReconciler.call(@user)

      assert_predicate @holding.reload, :payment_not_tracked?
      assert_predicate other.reload, :payment_paid?
      assert_equal 0, @user.reload.unclaimed_add_on_payments_count
    end

    test 'quantity multiplies and one subscription can cover several holdings' do
      newer = hold_shelf(@user, created_at: 1.day.from_now)
      subscribe(@user, @product, quantity: 2)

      PaymentReconciler.call(@user)

      assert_predicate @holding.reload, :payment_paid?
      assert_predicate newer.reload, :payment_paid?
      assert_equal 0, @user.reload.unclaimed_add_on_payments_count
    end

    test 'includes membership does not add add-on units' do
      @product.update!(includes_membership: true)
      newer = hold_shelf(@user, created_at: 1.day.from_now)
      subscribe(@user, @product, quantity: 1)
      state = @user.membership_state

      PaymentReconciler.call(@user)

      assert_predicate @holding.reload, :payment_paid?
      assert_predicate newer.reload, :payment_unpaid?
      assert_equal state, @user.reload.membership_state
    end

    test 'a second run is idempotent and stamps the change time only when status changes' do
      subscribe(@user, @product)
      travel_to Time.zone.local(2026, 6, 1, 9, 0, 0) do
        PaymentReconciler.call(@user)
      end
      stamped = @holding.reload.payment_status_changed_at
      journals = Journal.where(user: @user, action: 'add_on_payment_changed').count

      travel_to Time.zone.local(2026, 6, 2, 9, 0, 0) do
        PaymentReconciler.call(@user)
      end

      assert_equal stamped, @holding.reload.payment_status_changed_at
      assert_equal journals, Journal.where(user: @user, action: 'add_on_payment_changed').count
      assert_not Journal.find_by!(user: @user, action: 'add_on_payment_changed').highlight
    end

    test 'an uncovered holding that was paid becomes lapsed and stays lapsed' do
      lapsed_template
      subscription = subscribe(@user, @product)
      PaymentReconciler.call(@user)
      subscription.update!(status: 'CANCELLED')

      assert_difference -> { ActionMailer::Base.deliveries.size }, 1 do
        PaymentReconciler.call(@user)
      end
      assert_predicate @holding.reload, :payment_lapsed?
      assert @holding.recharge_subscription_id.nil?
      assert(Journal.where(user: @user, action: 'add_on_payment_changed', highlight: true)
                    .any? { |entry| entry.changes_json.dig('Payment status', 'to') == 'lapsed' })

      assert_no_difference -> { ActionMailer::Base.deliveries.size } do
        PaymentReconciler.call(@user)
      end
      assert_predicate @holding.reload, :payment_lapsed?
    end

    test 'a paused subscription lapses a paid holding and an active one does not' do
      subscription = subscribe(@user, @product)
      PaymentReconciler.call(@user)
      PaymentReconciler.call(@user)
      assert_predicate @holding.reload, :payment_paid?

      subscription.update!(status: 'PAUSED')
      PaymentReconciler.call(@user)

      assert_predicate @holding.reload, :payment_lapsed?
      assert_predicate @holding, :active?
    end

    test 'an ignored product covers nothing even when an entitlement remains' do
      @product.update!(ignored: true)
      subscribe(@user, @product)

      PaymentReconciler.call(@user)

      assert_predicate @holding.reload, :payment_unpaid?
      assert_not @holding.payment_paid?
    end

    test 'pending holdings and unmapped plans stay not tracked' do
      pending = hold_shelf(users(:two), status: 'pending')
      subscribe(users(:two), @product)

      PaymentReconciler.call(users(:two))

      assert_predicate pending.reload, :payment_not_tracked?
      assert_equal 1, users(:two).reload.unclaimed_add_on_payments_count
    end

    test 'surplus units are the payments nobody has claimed' do
      subscribe(@user, @product, quantity: 3)

      PaymentReconciler.call(@user)

      assert_equal 2, @user.reload.unclaimed_add_on_payments_count
    end

    test 'dry run reports the change and writes nothing' do
      subscribe(@user, @product)

      changes = PaymentReconciler.call(@user, dry_run: true)

      assert_includes changes, 'Shelf: not_tracked → paid'
      assert_predicate @holding.reload, :payment_not_tracked?
      assert_equal 0, Journal.where(action: 'add_on_payment_changed').count
    end

    test 'unpaid inside the grace period is not an attention count and past it is' do
      MembershipSetting.instance.update!(add_on_payment_grace_days: 7)
      @holding.update_columns(payment_status: 'unpaid', payment_status_changed_at: 1.day.ago)
      assert_equal 0, PaymentAttention.call.unpaid_past_grace

      @holding.update_columns(payment_status_changed_at: 8.days.ago)

      assert_equal 1, PaymentAttention.call.unpaid_past_grace
    end
  end
end
