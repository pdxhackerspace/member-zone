# Authoritative catalog of member-facing notification categories and the mailer actions
# each covers. Admin-facing actions are excluded; see Notifications::DeliveryGate.
class NotificationCategory
  CHANNELS = %w[email slack].freeze
  SOURCES = %w[email_link self_service admin].freeze

  # +opt_out+ marks a category a member may switch off although no reminder backs it, and
  # +staff_privileges+ hides a category from members who could never receive it.
  Entry = Data.define(:key, :name, :description, :group, :reminder_key, :mailer_actions, :opt_out,
                      :staff_privileges)

  CATALOG = {
    # The lapse notice sits here rather than under membership_status so that one switch
    # covers everything a member hears about falling behind on dues, start to finish.
    'payment_overdue' => {
      name: 'Overdue dues and lapse notices',
      description: 'Reminders while your membership dues are past due, and the notice if your membership lapses.',
      group: 'Reminders',
      reminder_key: 'payment_overdue',
      mailer_actions: %w[payment_past_due membership_lapsed]
    },
    'orientation' => {
      name: 'Orientation reminders',
      description: 'Reminders to book your building access orientation.',
      group: 'Reminders',
      reminder_key: 'orientation',
      mailer_actions: %w[orientation_reminder]
    },
    'slack_signup' => {
      name: 'Slack signup reminders',
      description: 'Reminders to link your Slack account.',
      group: 'Reminders',
      reminder_key: 'slack_signup',
      mailer_actions: %w[slack_signup_reminder slack_signup_nag]
    },
    'parking_notices' => {
      name: 'Parking permit and ticket reminders',
      description: 'Expiration and follow-up reminders for parking permits and tickets.',
      group: 'Reminders',
      reminder_key: 'parking_notices',
      mailer_actions: %w[
        parking_permit_expiring_soon parking_ticket_expiring_soon
        parking_permit_expired parking_ticket_expired
        parking_permit_overdue_reminder parking_ticket_overdue_reminder
        parking_permit_final_reminder parking_ticket_final_reminder
      ]
    },
    'application_link' => {
      name: 'Application reminders',
      description: 'Reminders and verification emails during the membership application process.',
      group: 'Reminders',
      reminder_key: 'application_link',
      mailer_actions: %w[application_link_reminder application_email_verification]
    },
    'lapsed_access' => {
      name: 'Lapsed member access reminders',
      description: 'Reminder when you badge in after your membership has lapsed.',
      group: 'Reminders',
      reminder_key: 'lapsed_access',
      mailer_actions: %w[lapsed_access_reminder]
    },
    'parking_permit_details' => {
      name: 'Parking permit details reminders',
      description: 'Reminders to fill in a blank parking permit online.',
      group: 'Reminders',
      reminder_key: 'parking_permit_details',
      mailer_actions: %w[parking_permit_details_reminder]
    },
    'parking_arrival' => {
      name: 'Parking reminders when you arrive',
      description: 'A reminder when you arrive with an open parking permit or ticket, with a link to clear it.',
      group: 'Reminders',
      reminder_key: 'parking_arrival',
      mailer_actions: %w[parking_arrival_reminder]
    },
    # The device-issued emails sit here because the member asked for them at the kiosk moments
    # earlier, and the form link is the only way to get the permit they asked for.
    'parking_issued' => {
      name: 'Parking notices issued',
      description: 'Confirmation when a parking permit or ticket is created for you.',
      group: 'Parking',
      reminder_key: nil,
      mailer_actions: %w[parking_permit_issued parking_ticket_issued parking_permit_form_link
                         parking_permit_blank_issued]
    },
    'membership_status' => {
      name: 'Membership status updates',
      description: 'Changes to your membership standing, including cancellation and sponsorship.',
      group: 'Membership',
      reminder_key: nil,
      mailer_actions: %w[membership_cancelled membership_banned membership_sponsored]
    },
    'add_ons' => {
      name: 'Add-ons',
      description: 'When an add-on is added to your account, changed, or removed, ' \
                   'and when a request is approved or declined.',
      group: 'Membership',
      reminder_key: nil,
      opt_out: true,
      mailer_actions: %w[add_on_added add_on_changed add_on_removed add_on_approved add_on_declined
                         add_on_payment_needed add_on_payment_lapsed]
    },
    'application_outcome' => {
      name: 'Application updates',
      description: 'Receipt and outcome emails for your membership application.',
      group: 'Membership',
      reminder_key: nil,
      mailer_actions: %w[application_received application_approved application_rejected]
    },
    'training' => {
      name: 'Training records',
      description: 'When you are marked trained, granted trainer capability, or your training is paused or resumed.',
      group: 'Training',
      reminder_key: nil,
      mailer_actions: %w[training_completed trainer_capability_granted training_paused training_resumed]
    },
    'training_requests' => {
      name: 'Training requests',
      description: 'When someone requests training from you or about you.',
      group: 'Training',
      reminder_key: nil,
      mailer_actions: %w[training_requested]
    },
    'training_request_reminder' => {
      name: 'Training request reminders',
      description: 'Reminders while a training request you can train is still open.',
      group: 'Training',
      reminder_key: 'training_request',
      mailer_actions: %w[training_request_reminder]
    },
    # Mandatory: a member who switched this off could miss that a tool now requires training.
    'training_enforcement' => {
      name: 'Training enforcement changes',
      description: 'When training for a topic becomes required, or stops being required.',
      group: 'Training',
      reminder_key: nil,
      mailer_actions: %w[training_topic_enforcement_changed]
    },
    'training_resource_updates' => {
      name: 'Training document and link updates',
      description: 'When documents or links change for a topic you are trained in or train.',
      group: 'Training',
      reminder_key: 'training_resource_updates',
      mailer_actions: %w[training_resources_updated]
    },
    'messages' => {
      name: 'Direct messages',
      description: 'Messages sent to you through Member Zone.',
      group: 'Messages',
      reminder_key: nil,
      mailer_actions: %w[message_received]
    },
    'credentials' => {
      name: 'Credential notices',
      description: 'Warnings before your API keys and app passwords expire, and notices when they are revoked.',
      group: 'Account',
      reminder_key: nil,
      opt_out: true,
      mailer_actions: %w[credential_expiring_soon credential_expired credentials_revoked]
    },
    # Not opt-out-able by default: it is the only warning before a token stops working.
    'api_tokens' => {
      name: 'API token expiry warnings',
      description: 'Warnings before an API token you are responsible for expires.',
      group: 'Account',
      reminder_key: 'api_token_expiry',
      mailer_actions: %w[api_token_expiring_soon]
    },
    'account_security' => {
      name: 'Account security',
      description: 'Login links and related account access emails.',
      group: 'Account',
      reminder_key: nil,
      mailer_actions: %w[login_link_sent login_link_expired]
    },
    'invitations' => {
      name: 'Invitations',
      description: 'Your invitation to create a Member Zone account.',
      group: 'Account',
      reminder_key: nil,
      mailer_actions: %w[member_invitation]
    },
    # Operational mail for staff, but unlike the admin digests it is optional: whoever holds an
    # alert privilege can still turn it off, and the audit log itself keeps every match.
    'audit_log_alerts' => {
      name: 'Audit log alerts',
      description: 'Emails when a new audit log entry matches an alert rule for a log you follow.',
      group: 'Staff',
      reminder_key: nil,
      opt_out: true,
      staff_privileges: %w[audit_logs.alerts_all audit_logs.alerts],
      mailer_actions: %w[audit_log_alert]
    }
  }.freeze

  ADMIN_MAILER_ACTIONS = MailRecipientGuard::ADMIN_MAILER_ACTIONS.freeze

  class << self
    def all
      @all ||= CATALOG.map { |key, attrs| build_entry(key, attrs) }
    end

    def find(key)
      attrs = CATALOG[key.to_s]
      attrs ? build_entry(key.to_s, attrs) : nil
    end

    def for_mailer_action(action)
      action = action.to_s
      return nil if ADMIN_MAILER_ACTIONS.include?(action)

      @mailer_action_index ||= build_mailer_action_index
      key = @mailer_action_index[action]
      key ? find(key) : nil
    end

    # Staff-only categories show up only for accounts holding one of their privileges.
    def grouped_for_member(user = nil)
      all.select { |entry| visible_to?(entry, user) }.group_by(&:group)
    end

    def reminder_backed
      all.select(&:reminder_key)
    end

    def each_entry
      return enum_for(:each_entry) unless block_given?

      CATALOG.each_key { |key| yield find(key) }
    end

    def opt_out_allowed?(category_key)
      entry = find(category_key)
      return false unless entry
      return true if entry.opt_out
      return false unless entry.reminder_key

      ReminderSetting.find_by(key: entry.reminder_key)&.allow_opt_out? == true
    end

    def member_mailer_actions
      CATALOG.values.flat_map { |attrs| attrs[:mailer_actions] }
    end

    private

    def build_entry(key, attrs)
      Entry.new(
        key: key,
        name: attrs[:name],
        description: attrs[:description],
        group: attrs[:group],
        reminder_key: attrs[:reminder_key],
        mailer_actions: attrs[:mailer_actions].freeze,
        opt_out: attrs.fetch(:opt_out, false),
        staff_privileges: attrs.fetch(:staff_privileges, []).freeze
      )
    end

    def visible_to?(entry, user)
      return true if entry.staff_privileges.empty?

      entry.staff_privileges.any? { |key| user&.can_for_any_topic?(key) }
    end

    def build_mailer_action_index
      CATALOG.each_with_object({}) do |(key, attrs), index|
        attrs[:mailer_actions].each { |action| index[action] = key }
      end
    end
  end
end
