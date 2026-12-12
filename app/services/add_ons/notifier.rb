module AddOns
  # Pending requests mail staff. Adding, changing, removing, approving, and declining mail
  # the member. QueuedMail applies Notifications::DeliveryGate, including an add-on opt-out.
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

    def added(user_add_on)
      enqueue(:add_on_added, user_add_on.user, user_add_on, staff: false)
    end

    def changed(user_add_on, lines)
      enqueue(:add_on_changed, user_add_on.user, user_add_on, staff: false, **change_variables(lines))
    end

    def removed(user_add_on)
      enqueue(:add_on_removed, user_add_on.user, user_add_on, staff: false)
    end

    def payment_lapsed(user_add_on)
      enqueue(:add_on_payment_lapsed, user_add_on.user, user_add_on, staff: false)
    end

    def enqueue(action, recipient, user_add_on, staff:, **extra)
      variables = AddOnMailVariables.from(user_add_on, staff: staff).merge(extra)
      QueuedMail.enqueue(action, recipient, **variables)
    rescue StandardError => e
      Rails.logger.error("[AddOns::Notifier] could not queue #{action}: #{e.class}")
      nil
    end

    def change_variables(lines)
      { add_on_changes: lines.join("\n"), add_on_changes_html: change_list_html(lines) }
    end

    def change_list_html(lines)
      items = lines.map { |line| "<li>#{ERB::Util.html_escape(line)}</li>" }
      "<ul>#{items.join}</ul>"
    end

    def staff_recipients
      ids = User.admin.pluck(:id) | User.with_privilege('add_ons.assign').pluck(:id)
      User.where(id: ids, active: true).select { |user| user.email.present? }
    end
  end
end
