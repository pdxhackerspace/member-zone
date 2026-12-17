module Membership
  # Past-due reminders queued while we still believed the member owed us. A cancellation
  # — from them, from a provider, or from the reconciler — means nobody should have to
  # review one, and an approved one is a send waiting to happen. Rejecting stops it:
  # QueuedMailDeliveryJob re-checks the status before sending.
  class WithdrawOverdueReminders
    STATUSES = %w[pending approved].freeze

    def self.call(user, dry_run: false)
      reminders = QueuedMail.where(recipient: user, mailer_action: 'payment_past_due', sent_at: nil,
                                   status: STATUSES).to_a
      reminders.each { |mail| mail.reject!(nil) } unless dry_run
      reminders.size
    end
  end
end
