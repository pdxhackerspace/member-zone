# The Reminders page's view of outstanding training requests, kept out of
# ReminderSettingsController so the controller stays inside its size limit.
module TrainingRequestReminderData
  extend ActiveSupport::Concern

  private

  def training_request_counts
    { due: Reminders::TrainingRequestEligibility.count_due,
      context: "#{Reminders::TrainingRequestEligibility.total_awaiting} still waiting",
      note: 'Sent to the topic\'s trainers rather than to the member who asked. Trainers can opt out.' }
  end

  def load_training_request_show_data
    @pagy, @due_training_requests = pagy(Reminders::TrainingRequestEligibility.due, limit: self.class::PER_PAGE)
    @training_request_due_count = @pagy.count
    @training_request_awaiting_count = Reminders::TrainingRequestEligibility.total_awaiting
    load_delivery_index(@due_training_requests)
  end
end
