class ReminderSetting
  # Kept beside the catalog so ReminderSetting itself stays within the class-length limit.
  module TrainingRequestCatalog
    ATTRIBUTES = {
      name: 'Training request reminder',
      description: 'Reminds a topic\'s trainers that a training request is still waiting. Stops when the training ' \
                   'is recorded or the request is dismissed.',
      # Ships off. The request email already went out; this is the follow-up, and an admin turns it on.
      enabled: false,
      allow_opt_out: true,
      anchor_description: 'the request',
      start_offset_days: 5,
      interval_days: 5,
      max_reminders: nil,
      reminder_mailer_actions: %w[training_request_reminder],
      email_template_keys: %w[training_request_reminder]
    }.freeze
  end
end
