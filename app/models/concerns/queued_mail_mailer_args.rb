module QueuedMailMailerArgs
  extend ActiveSupport::Concern

  PARKING_MAILER_ACTIONS = %w[
    parking_permit_issued parking_ticket_issued
    parking_permit_expired parking_ticket_expired
    parking_permit_expiring_soon parking_ticket_expiring_soon
    parking_permit_overdue_reminder parking_ticket_overdue_reminder
    parking_permit_final_reminder parking_ticket_final_reminder
  ].freeze

  module StandardArgs
    module_function

    def build(action, user, to_addr, extra_args)
      case action.to_s
      when 'admin_new_application'
        [user, to_addr || extra_args[:admin_email], extra_args.slice(:application_url)]
      when 'payment_past_due'
        [user, { days_overdue: extra_args[:days_overdue] }.compact]
      when 'membership_cancelled', 'membership_banned', 'application_rejected'
        [user, { reason: extra_args[:reason] }.compact]
      when 'training_completed', 'trainer_capability_granted', 'training_resumed', 'training_paused'
        [user, extra_args.slice(:training_topic, :pause_reason)]
      when 'training_requested'
        [user, extra_args.slice(:training_topic, :requester_name, :requester_email, :requester_slack,
                                :share_contact_info, :recipient_role, :trainer_names, :to)]
      when 'credential_expiring_soon', 'credential_expired'
        [user, extra_args.slice(:credential_name, :credential_expires_at)]
      when 'credentials_revoked'
        [user, extra_args.slice(:credential_names, :credential_reason)]
      when 'login_link_sent'
        [user, extra_args.slice(:login_url)]
      when 'training_topic_enforcement_changed' then [user, TrainingEnforcementMailVariables.mailer_args(extra_args)]
      when 'training_resources_updated'
        [user, extra_args.slice(:update_count, :updated_topics, :resource_updates_html, :resource_updates_text,
                                :profile_url)]
      else
        generic_mailer_args(action, user, extra_args)
      end
    end

    def generic_mailer_args(action, user, extra_args)
      actions = %w[add_on_requested add_on_added add_on_changed add_on_removed
                   add_on_approved add_on_declined add_on_payment_needed add_on_payment_lapsed]
      return [user, extra_args.slice(*AddOnMailVariables::KEYS)] if actions.include?(action.to_s)
      return [user, training_request_reminder_args(extra_args)] if action.to_s == 'training_request_reminder'

      [user]
    end

    def training_request_reminder_args(extra_args)
      extra_args.slice(:training_topic, :requester_name, :requester_email, :requester_slack,
                       :trainer_names, :contact_details, :contact_details_text, :request_age_days,
                       :training_request_url)
    end
  end

  # Applicant emails carry their opt-out link on the verification token rather than a user account.
  def application_verification_token
    verification_id = mailer_args&.dig('application_verification_id')
    return if verification_id.blank?

    ApplicationVerification.find_by(id: verification_id)&.token
  end

  class_methods do
    def dispatch_mailer(action, mailer_args)
      if mailer_args.last.is_a?(Hash)
        *positional, keyword_args = mailer_args
        MemberMailer.public_send(action, *positional, **keyword_args)
      else
        MemberMailer.public_send(action, *mailer_args)
      end
    end

    def build_mailer_args(action, user, to_addr, extra_args)
      return parking_mailer_args(user, extra_args) if PARKING_MAILER_ACTIONS.include?(action.to_s)

      StandardArgs.build(action, user, to_addr, extra_args)
    end

    def parking_mailer_args(user, extra_args)
      [user, extra_args.slice(:location, :location_detail, :description, :expires_at, :notice_type,
                              :parking_notice_id)]
    end
  end
end
