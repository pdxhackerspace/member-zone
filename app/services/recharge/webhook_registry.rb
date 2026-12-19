module Recharge
  # Compares the webhooks Recharge has on file with the topics and address this app
  # expects. It reports; it never registers or deletes a webhook.
  class WebhookRegistry
    EXPECTED_TOPICS = %w[
      subscription/created
      subscription/cancelled
      subscription/activated
      subscription/paused
      subscription/deleted
      charge/paid
      charge/failed
      charge/max_retries_reached
      charge/refunded
    ].freeze

    Result = Struct.new(:ok, :missing_topics, :wrong_address, :expected_address, :checked_at, :error,
                        keyword_init: true) do
      def ok?
        ok
      end
    end

    def self.call(client: Client.new)
      new(client).call
    end

    def initialize(client)
      @client = client
    end

    def call
      result = inspect_hooks
      persist(result)
      report(result) unless result.ok?
      result
    rescue StandardError => e
      result = Result.new(ok: false, missing_topics: EXPECTED_TOPICS, wrong_address: [],
                          expected_address: expected_address, checked_at: Time.current, error: e.message)
      persist(result)
      ErrorReporting.report(e, context: { recharge: 'webhook_registry' })
      result
    end

    private

    def inspect_hooks
      hooks = @client.webhooks
      ours = hooks.reject { |hook| address_mismatch?(hook) }
      missing = EXPECTED_TOPICS - ours.map { |hook| hook['topic'].to_s }
      wrong = hooks.select { |hook| address_mismatch?(hook) && missing.include?(hook['topic'].to_s) }
      Result.new(ok: missing.empty?, missing_topics: missing, wrong_address: wrong,
                 expected_address: expected_address, checked_at: Time.current, error: nil)
    end

    def address_mismatch?(hook)
      expected = expected_address
      return false if expected.blank?

      hook['address'].to_s.delete_suffix('/') != expected.delete_suffix('/')
    end

    def expected_address
      IncomingWebhook.find_by(webhook_type: 'recharge')&.webhook_url
    end

    def persist(result)
      PaymentProcessor.for('recharge').update!(webhook_health: serialize(result))
    end

    def serialize(result)
      {
        'ok' => result.ok,
        'missing_topics' => result.missing_topics,
        'wrong_address' => result.wrong_address,
        'expected_address' => result.expected_address,
        'checked_at' => result.checked_at&.iso8601,
        'error' => result.error
      }
    end

    def report(result)
      detail = []
      detail << "missing #{result.missing_topics.join(', ')}" if result.missing_topics.any?
      detail << "#{result.wrong_address.size} webhook(s) pointed at the wrong address" if result.wrong_address.any?
      ErrorReporting.report_message("Recharge webhooks need attention: #{detail.join('; ')}",
                                    context: { missing_topics: result.missing_topics,
                                               expected_address: result.expected_address },
                                    severity: :warning)
    end
  end
end
