module Reminders
  # The repeating payment reminder. The one-time "payment stopped" mail is not this;
  # that goes out from the reconciler when a holding moves to lapsed.
  class NotifyAddOnUnpaid
    def self.call(now: Time.current)
      new(now: now).call
    end

    def initialize(now:)
      @now = now
    end

    def call
      return unless ReminderSetting.enabled?('add_on_unpaid')

      AddOnUnpaidEligibility.candidates(now: @now).find_each { |holding| notify(holding) }
    end

    private

    def notify(holding)
      holding.with_lock do
        return unless AddOnUnpaidEligibility.due?(holding, now: @now)

        result = deliver(holding)
        record(holding, result)
      end
    end

    def deliver(holding)
      QueuedMail.enqueue(:add_on_payment_needed, holding.user, **mail_args(holding))
    rescue StandardError => e
      Rails.logger.error("[NotifyAddOnUnpaid] user_add_on_id=#{holding.id} #{e.class}: #{e.message}")
      nil
    end

    def mail_args(holding)
      AddOnMailVariables.from(holding, staff: false).merge(
        reason: "Payment needed for #{holding.add_on.name}",
        user_add_on_id: holding.id
      )
    end

    def record(holding, result)
      return unless result.is_a?(QueuedMail::ImmediateDelivery)

      AddOnUnpaidEligibility.record_delivery!(holding, at: @now)
    end
  end
end
