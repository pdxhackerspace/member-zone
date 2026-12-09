module AddOns
  # Pending requests mail staff. Approval and decline mail the member. Both go through
  # QueuedMail, so Notifications::DeliveryGate applies the same way it does for every other email.
  module Notifier
    module_function

    def requested(user_add_on)
      return unless user_add_on.pending?

      staff_recipients.each { |admin| enqueue(:add_on_requested, admin, user_add_on, staff: true) }
    end

    def approved(user_add_on)
      enqueue(:add_on_approved, user_add_on.user, user_add_on, staff: false)
    end

    def declined(user_add_on)
      enqueue(:add_on_declined, user_add_on.user, user_add_on, staff: false)
    end

    def enqueue(action, recipient, user_add_on, staff:)
      QueuedMail.enqueue(action, recipient, **AddOnMailVariables.from(user_add_on, staff: staff))
    rescue StandardError => e
      Rails.logger.error("[AddOns::Notifier] could not queue #{action}: #{e.class}")
      nil
    end

    def staff_recipients
      ids = User.admin.pluck(:id) | User.with_privilege('add_ons.assign').pluck(:id)
      User.where(id: ids, active: true).select { |user| user.email.present? }
    end
  end
end
