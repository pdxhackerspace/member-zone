class ReminderSetting
  # Kept beside the catalog so ReminderSetting itself stays within the class-length limit.
  module AddOnUnpaidCatalog
    ATTRIBUTES = {
      name: 'Unpaid add-on reminder',
      description: 'Reminds a member to pay for an add-on once the add-on payment grace period has passed and ' \
                   'nothing they subscribe to covers it. Repeats until they pay, the add-on ends, or they opt out.',
      # Ships on: an unpaid add-on that nobody is told about stays unpaid.
      enabled: true,
      allow_opt_out: true,
      anchor_description: 'the add-on becoming unpaid',
      start_offset_days: 0,
      interval_days: 7,
      max_reminders: nil,
      reminder_mailer_actions: %w[add_on_payment_needed],
      email_template_keys: %w[add_on_payment_needed]
    }.freeze
  end
end
