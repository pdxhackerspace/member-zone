require 'test_helper'

module Recharge
  class SubscriptionFullSyncJobTest < ActiveSupport::TestCase
    test 'marks a stored active subscription deleted when the full read no longer returns it' do
      kept = RechargeSubscription.create!(recharge_id: 'kept-sub', status: 'ACTIVE', last_synced_at: 2.days.ago)
      missing = RechargeSubscription.create!(recharge_id: 'missing-sub', status: 'ACTIVE', last_synced_at: 2.days.ago)
      client = FakeClient.new([{ recharge_subscription_id: 'kept-sub', status: 'ACTIVE', product_title: 'Monthly' }])

      with_recharge_enabled do
        stub_client(client) { SubscriptionFullSyncJob.new.perform }
      end

      assert_equal 'ACTIVE', kept.reload.status
      assert_equal 'DELETED', missing.reload.status
    end

    test 'does not delete a subscription stored after the full read started' do
      client = FakeClient.new([], create_during_fetch: true)

      with_recharge_enabled do
        stub_client(client) { SubscriptionFullSyncJob.new.perform }
      end

      assert_equal 'ACTIVE', RechargeSubscription.find_by!(recharge_id: 'concurrent-sub').status
    end

    private

    def with_recharge_enabled
      settings = RechargeConfig.settings
      previous = settings.api_key
      settings.api_key = 'test-key'
      yield
    ensure
      settings.api_key = previous
    end

    def stub_client(client)
      original = Client.method(:new)
      Client.define_singleton_method(:new) { |*_args, **_kwargs| client }
      yield
    ensure
      Client.define_singleton_method(:new, original)
    end

    class FakeClient
      def initialize(subscriptions, create_during_fetch: false)
        @subscriptions = subscriptions
        @create_during_fetch = create_during_fetch
      end

      def all_subscriptions
        if @create_during_fetch
          RechargeSubscription.create!(recharge_id: 'concurrent-sub', status: 'ACTIVE', last_synced_at: Time.current)
        end
        @subscriptions
      end
    end
  end
end
