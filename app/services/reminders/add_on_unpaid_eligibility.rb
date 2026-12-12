module Reminders
  # An active add-on that is unpaid and past the payment grace period. The cadence counts
  # from the moment it became unpaid, and the grace period is what keeps the first reminder
  # from going out the same day.
  class AddOnUnpaidEligibility
    extend Cadence

    REMINDER_KEY = 'add_on_unpaid'.freeze

    def self.reminder_key
      REMINDER_KEY
    end

    def self.anchor(holding)
      holding.payment_status_changed_at
    end

    def self.candidates(now: Time.current)
      UserAddOn.active.where(payment_status: 'unpaid')
               .where(payment_status_changed_at: ..grace_cutoff(now))
               .includes(:user, :add_on, :membership_plan)
    end

    def self.due?(holding, now: Time.current)
      eligible?(holding, now: now) && cadence_due?(holding, now: now)
    end

    def self.eligible?(holding, now:)
      holding.active? && holding.payment_unpaid? && past_grace?(holding, now)
    end

    def self.past_grace?(holding, now)
      changed = holding.payment_status_changed_at
      changed.present? && changed <= grace_cutoff(now)
    end

    def self.grace_cutoff(now)
      now - MembershipSetting.add_on_payment_grace_days.days
    end
  end
end
