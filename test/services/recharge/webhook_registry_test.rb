require 'test_helper'

module Recharge
  class WebhookRegistryTest < ActiveSupport::TestCase
    setup do
      IncomingWebhook.find_or_create_by!(webhook_type: 'recharge') do |webhook|
        webhook.name = 'Recharge'
        webhook.slug = 'recharge-registry'
        webhook.enabled = true
      end
    end

    test 'reports a missing topic' do
      client = FakeClient.new([{ 'topic' => 'subscription/created', 'address' => expected_address }])
      result = WebhookRegistry.new(client).call

      assert_not result.ok?
      assert_includes result.missing_topics, 'subscription/deleted'
      assert_includes result.missing_topics, 'charge/paid'
    end

    test 'is ok when every expected topic is registered at the expected address' do
      hooks = WebhookRegistry::EXPECTED_TOPICS.map { |topic| { 'topic' => topic, 'address' => expected_address } }
      result = WebhookRegistry.new(FakeClient.new(hooks)).call

      assert result.ok?
      assert_empty result.missing_topics
    end

    test 'stores the last check on the Recharge processor' do
      client = FakeClient.new([{ 'topic' => 'subscription/created', 'address' => expected_address }])
      WebhookRegistry.new(client).call

      health = PaymentProcessor.for('recharge').reload.webhook_health
      assert_equal false, health['ok']
      assert_includes health['missing_topics'], 'charge/paid'
      assert health['checked_at'].present?
    end

    private

    def expected_address
      IncomingWebhook.find_by(webhook_type: 'recharge').webhook_url
    end

    class FakeClient
      def initialize(hooks)
        @hooks = hooks
      end

      def webhooks
        @hooks
      end
    end
  end
end
