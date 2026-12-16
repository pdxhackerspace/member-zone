module AddOns
  class UnpaidReminderJob < ApplicationJob
    queue_as :default

    def perform
      Reminders::NotifyAddOnUnpaid.call
    end
  end
end
