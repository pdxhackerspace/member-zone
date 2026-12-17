class TrainingRequestReminderJob < ApplicationJob
  queue_as :default

  def perform
    Reminders::NotifyTrainingRequest.call
  end
end
