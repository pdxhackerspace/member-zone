require 'test_helper'
require_relative '../../support/add_on_payment_helper'

module Recharge
  class WebhookHandlerTest < ActiveSupport::TestCase
    include AddOnPaymentHelper

    test 'a new subscription brings back a cancelled member still covered' do
      user = cancelled_member('webhook-covered', dues_due_at: 20.days.from_now)
      started_at = 1.day.ago

      handle('subscription/created', user, id: 501, created_at: started_at.iso8601)

      assert_equal 'current_member', user.reload.membership_state
      assert_not_predicate user, :cancellation_recorded?
      assert_equal started_at.to_i, user.payment_events.pick(:occurred_at).to_i
    end

    # The first charge on the new subscription brings them back; the subscription is on file.
    test 'a new subscription does not bring back a member who already went inactive' do
      user = cancelled_member('webhook-lapsed', dues_due_at: 10.days.ago)
      user.update_columns(membership_state: 'inactive_member', membership_state_entered_at: 10.days.ago)

      handle('subscription/created', user, id: 502, created_at: 1.hour.ago.iso8601)

      user.reload
      assert_equal 'inactive_member', user.membership_state
      assert user.payment_events.exists?(event_type: 'subscription_started')
      assert_not_predicate user, :cancellation_on_file?
    end

    # A webhook can arrive long after Recharge sent it. Dating it from arrival would put it
    # after a cancellation the member made in between, and the repair could not undo that.
    test 'a late webhook for a subscription that predates the cancellation does not revive them' do
      user = cancelled_member('webhook-late', dues_due_at: 20.days.from_now)
      started_at = 1.year.ago

      handle('subscription/created', user, id: 503, created_at: started_at.iso8601)

      user.reload
      assert_equal 'cancelled_member', user.membership_state
      assert_not user.returned_after?(user.membership_cancelled_at)
      assert_equal started_at.to_i, user.payment_events.pick(:occurred_at).to_i
    end

    test 'resuming a subscription uses the time it was reactivated' do
      user = cancelled_member('webhook-resumed', dues_due_at: 20.days.from_now)

      handle('subscription/activated', user, id: 504, updated_at: 1.year.ago.iso8601)

      assert_equal 'cancelled_member', user.reload.membership_state
    end

    test 'subscription/deleted is treated as a cancellation and marks the stored row deleted' do
      user = User.create!(authentik_id: 'webhook-deleted', full_name: 'Deleted Sub',
                          email: 'webhook-deleted@example.com', payment_type: 'recharge',
                          membership_state: 'current_member', dues_due_at: 20.days.from_now)
      RechargeSubscription.create!(recharge_id: '505', status: 'ACTIVE', user: user, customer_id: 'c-505')

      handle('subscription/deleted', user, id: 505, updated_at: 1.hour.ago.iso8601)

      assert_equal 'DELETED', RechargeSubscription.find_by!(recharge_id: '505').status
      assert_equal 'cancelled_member', user.reload.membership_state
    end

    test 'deleting an add-on subscription does not cancel membership' do
      user = User.create!(authentik_id: 'webhook-addon-deleted', full_name: 'Add-on Deleted',
                          email: 'webhook-addon-deleted@example.com', payment_type: 'recharge',
                          membership_state: 'current_member', dues_due_at: 20.days.from_now)
      product = map_shelf
      subscribe(user, product, recharge_id: '506', customer_id: 'c-506')

      handle('subscription/deleted', user, id: 506, updated_at: 1.hour.ago.iso8601)

      assert_equal 'DELETED', RechargeSubscription.find_by!(recharge_id: '506').status
      assert_equal 'current_member', user.reload.membership_state
    end

    private

    def cancelled_member(authentik_id, dues_due_at:)
      user = User.create!(authentik_id: authentik_id, full_name: authentik_id.titleize,
                          email: "#{authentik_id}@example.com", payment_type: 'recharge',
                          membership_state: 'current_member', dues_due_at: dues_due_at)
      user.update_columns(membership_state: 'cancelled_member', membership_cancelled_at: 40.days.ago,
                          membership_state_entered_at: 40.days.ago)
      user.reload
    end

    def handle(topic, user, id:, **times)
      payload = { 'subscription' => { 'id' => id, 'email' => user.email, 'price' => '40.00',
                                      'product_title' => 'Membership', **times.stringify_keys } }
      WebhookHandler.new(topic: topic, payload: payload).call
    end
  end
end
