# Mailer for member-related notifications
# Uses database templates when available, falls back to view templates
# rubocop:disable-next Metrics/ClassLength -- many small mailer actions; extraction would fragment templates
class MemberMailer < ApplicationMailer
  include Rails.application.routes.url_helpers
  include AddOnMailer

  UrgentDigestItem = Data.define(:title, :detail, :url)

  PARKING_NOTICE_IVARS = %i[
    location location_detail description expires_at notice_type parking_notice_url
    parking_clear_html parking_clear_text parking_clear_url parking_clear_deadline
  ].freeze

  PARKING_PERMIT_DEVICE_SUBJECTS = {
    'parking_permit_form_link' => 'Fill in your parking permit',
    'parking_permit_blank_issued' => 'Your parking permit',
    'parking_permit_details_reminder' => 'Please fill in your parking permit'
  }.freeze

  # Sent when a new member application is submitted
  def application_received(user)
    @user = user
    @organization = organization_name

    if send_from_template('application_received', user)
      # Email sent from database template
    else
      mail(
        to: @user.email,
        subject: "#{@organization}: Application Received"
      )
    end
  end

  # Sent when a member application is approved
  def application_approved(user)
    @user = user
    @organization = organization_name

    if send_from_template('application_approved', user)
      # Email sent from database template
    else
      mail(
        to: @user.email,
        subject: "#{@organization}: Welcome! Your Application Has Been Approved"
      )
    end
  end

  # Sent when a membership application is rejected (+recipient+ may be a User or ApplicantMailRecipient)
  def application_rejected(recipient, opts = {})
    reason = opts.is_a?(Hash) ? opts[:reason] : opts
    @user = recipient
    @organization = organization_name
    @reason = reason

    extra_vars = {}
    extra_vars[:reason] = reason if reason.present?

    if send_from_template('application_rejected', recipient, extra_vars)
      # Email sent from database template
    else
      mail(
        to: recipient.email,
        subject: "#{@organization}: Update on Your Membership Application"
      )
    end
  end

  # Sent when a member's payment is past due
  def payment_past_due(user, days_overdue: nil)
    @user = user
    @organization = organization_name
    @days_overdue = days_overdue

    @cancel_membership_url = Membership::CancellationNoticeCopy.url_for(user)
    extra_vars = {
      days_overdue: days_overdue ? " by #{days_overdue} days" : '',
      cancel_membership_url: @cancel_membership_url
    }

    if send_from_template('payment_past_due', user, extra_vars)
      # Email sent from database template
    else
      mail(
        to: @user.email,
        subject: "#{@organization}: Payment Reminder"
      )
    end
  end

  # Sent when a membership is cancelled (voluntary or involuntary)
  def membership_cancelled(user, opts = {})
    reason = opts.is_a?(Hash) ? opts[:reason] : opts
    @user = user
    @organization = organization_name
    @reason = reason

    extra_vars = { reason: reason.present? ? "<p><strong>Reason:</strong> #{reason}</p>" : '' }

    if send_from_template('membership_cancelled', user, extra_vars)
      # Email sent from database template
    else
      mail(
        to: @user.email,
        subject: "#{@organization}: Membership Cancelled"
      )
    end
  end

  # Sent when a member is banned
  def membership_banned(user, opts = {})
    reason = opts.is_a?(Hash) ? opts[:reason] : opts
    @user = user
    @organization = organization_name
    @reason = reason

    extra_vars = { reason: reason.present? ? "<p><strong>Reason:</strong> #{reason}</p>" : '' }

    if send_from_template('membership_banned', user, extra_vars)
      # Email sent from database template
    else
      mail(
        to: @user.email,
        subject: "#{@organization}: Account Suspended"
      )
    end
  end

  def membership_lapsed(user)
    @user = user
    @organization = organization_name

    if send_from_template('membership_lapsed', user)
      # Email sent from database template
    else
      mail(
        to: @user.email,
        subject: "#{@organization}: Your Membership Dues Have Lapsed"
      )
    end
  end

  def membership_sponsored(user)
    @user = user
    @organization = organization_name

    if send_from_template('membership_sponsored', user)
      # Email sent from database template
    else
      mail(
        to: @user.email,
        subject: "#{@organization}: Your Membership Has Been Sponsored!"
      )
    end
  end

  def training_completed(user, training_topic:)
    @user = user
    @organization = organization_name
    @training_topic = training_topic

    extra_vars = { training_topic: training_topic }

    if send_from_template('training_completed', user, extra_vars)
      # Email sent from database template
    else
      mail(
        to: @user.email,
        subject: "#{@organization}: You're Now Trained in #{training_topic}!"
      )
    end
  end

  # Keywords from the queue, or a positional hash when a pending message is rebuilt.
  def training_request_reminder(user, opts = {}, **keywords)
    assign_training_request_reminder(user, opts.to_h.merge(keywords).symbolize_keys)
    return if send_from_template('training_request_reminder', user, training_request_reminder_vars)

    mail(to: user.email, subject: "#{@organization}: Training request still waiting - #{@training_topic}")
  end

  def training_requested(user, opts = {})
    assign_training_requested_instance_vars(user, opts)
    extra_vars = training_requested_template_vars
    to_address = training_requested_to_address(user, opts)

    if send_from_template('training_requested', user, extra_vars, to: to_address)
      # Email sent from database template
    else
      mail(
        to: to_address,
        subject: "#{@organization}: Training request for #{@training_topic}"
      )
    end
  end

  def training_resources_updated(user, opts = {})
    @user = user
    @organization = organization_name
    assign_training_resource_update(opts)

    if send_from_template('training_resources_updated', user, training_resource_update_extras)
      # Email sent from database template
    else
      mail(to: @user.email, subject: "#{@organization}: Updates for #{@updated_topics}")
    end
  end

  def training_topic_enforcement_changed(user, opts = {})
    @user = user
    @organization = organization_name
    @variables = TrainingEnforcementMailVariables.call((opts || {}).to_h.symbolize_keys)
    return if send_from_template('training_topic_enforcement_changed', user, @variables)

    mail(to: user.email,
         subject: "#{@organization}: Training for #{@variables[:training_topic]} is #{@variables[:enforcement_status]}")
  end

  def trainer_capability_granted(user, training_topic:)
    @user = user
    @organization = organization_name
    @training_topic = training_topic

    extra_vars = { training_topic: training_topic }

    if send_from_template('trainer_capability_granted', user, extra_vars)
      # Email sent from database template
    else
      mail(
        to: @user.email,
        subject: "#{@organization}: You Can Now Train Others in #{training_topic}!"
      )
    end
  end

  def training_paused(user, training_topic:, pause_reason: nil)
    @user = user
    @organization = organization_name
    @training_topic = training_topic
    @pause_reason = pause_reason

    extra_vars = { training_topic: training_topic }.merge(self.class.pause_reason_template_vars(pause_reason))

    return if send_from_template('training_paused', user, extra_vars)

    mail(to: @user.email, subject: "#{@organization}: Your #{training_topic} Training Is Paused")
  end

  def training_resumed(user, training_topic:)
    @user = user
    @organization = organization_name
    @training_topic = training_topic

    return if send_from_template('training_resumed', user, { training_topic: training_topic })

    mail(to: @user.email, subject: "#{@organization}: Your #{training_topic} Training Has Resumed")
  end

  def parking_permit_issued(user, opts = {})
    send_parking_notice_mail('parking_permit_issued', user, opts)
  end

  def parking_ticket_issued(user, opts = {})
    send_parking_notice_mail('parking_ticket_issued', user, opts)
  end

  def parking_permit_expired(user, opts = {})
    send_parking_notice_mail('parking_permit_expired', user, opts)
  end

  def parking_ticket_expired(user, opts = {})
    send_parking_notice_mail('parking_ticket_expired', user, opts)
  end

  def parking_permit_expiring_soon(user, opts = {})
    send_parking_notice_mail('parking_permit_expiring_soon', user, opts)
  end

  def parking_ticket_expiring_soon(user, opts = {})
    send_parking_notice_mail('parking_ticket_expiring_soon', user, opts)
  end

  def parking_permit_overdue_reminder(user, opts = {})
    send_parking_notice_mail('parking_permit_overdue_reminder', user, opts)
  end

  def parking_ticket_overdue_reminder(user, opts = {})
    send_parking_notice_mail('parking_ticket_overdue_reminder', user, opts)
  end

  def parking_permit_final_reminder(user, opts = {})
    send_parking_notice_mail('parking_permit_final_reminder', user, opts)
  end

  def parking_ticket_final_reminder(user, opts = {})
    send_parking_notice_mail('parking_ticket_final_reminder', user, opts)
  end

  # Device-issued parking permits. These carry a no-login link that expires in hours, so they are
  # delivered directly rather than parked in the mail queue for review.
  def parking_permit_form_link(user, opts = {})
    send_parking_permit_device_mail('parking_permit_form_link', user, opts)
  end

  def parking_permit_blank_issued(user, opts = {})
    send_parking_permit_device_mail('parking_permit_blank_issued', user, opts)
  end

  def parking_permit_details_reminder(user, opts = {})
    send_parking_permit_device_mail('parking_permit_details_reminder', user, opts)
  end

  # Sent the moment a member arrives with open parking. The notice list is already rendered:
  # a template cannot loop, and the links inside expire, so this cannot wait in the review queue.
  def parking_arrival_reminder(user, opts = {})
    @user = user
    @organization = organization_name
    extra = opts.to_h.symbolize_keys
    extra.each { |name, value| instance_variable_set(:"@#{name}", value) }
    return if send_from_template('parking_arrival_reminder', user, extra)

    mail(to: user.email, subject: "#{@organization}: Open parking to take care of")
  end

  def application_email_verification(email, opts = {})
    @email = email
    @organization = organization_name
    @verification_url = opts[:verification_url] || opts['verification_url']
    @expires_in = opts[:expires_in] || opts['expires_in'] || '24 hours'
    @notification_verification_token = opts[:verification_token] || opts['verification_token']

    mail(
      to: email,
      subject: "#{@organization}: Verify Your Email to Begin Your Membership Application"
    )
  end

  def login_link_sent(user, opts = {})
    @user = user
    @organization = organization_name
    @login_url = opts[:login_url] || opts['login_url']

    if send_from_template('login_link_sent', user, { login_url: @login_url })
      # Email sent from database template
    else
      mail(
        to: @user.email,
        subject: "#{@organization}: Your Login Link"
      )
    end
  end

  def login_link_expired(user, _opts = {})
    @user = user
    @organization = organization_name

    if send_from_template('login_link_expired', user)
      # Email sent from database template
    else
      mail(
        to: @user.email,
        subject: "#{@organization}: Your Login Link Has Expired"
      )
    end
  end

  # Notify admins of a new application (+opts+ may include +:application_url+ for that application’s admin page).
  def admin_new_application(applicant, admin_email, opts = {})
    opts = opts.symbolize_keys
    @user = applicant
    @organization = organization_name
    @admin_email = admin_email
    explicit_url = opts[:application_url].presence
    @application_url = explicit_url || membership_applications_fallback_url
    extra_vars = { application_url: @application_url }

    if send_from_template('admin_new_application', applicant, extra_vars, to: admin_email)
      # Email sent from database template
    else
      mail(
        to: admin_email,
        subject: "#{@organization}: New Member Application - #{@user.display_name}"
      )
    end
  end

  # Notify ED / Assistant ED trained staff (+deliver_later+, not QueuedMail).
  # +applicant+ comes from +QueuedMail.applicant_recipient_for(application)+.
  def staff_new_application(application, staff_email)
    applicant = QueuedMail.applicant_recipient_for(application)
    @user = applicant
    @organization = organization_name
    @application_url = membership_application_url(application)

    extra_vars = { application_url: @application_url }

    if send_from_template('staff_new_application', applicant, extra_vars, to: staff_email)
      # Email sent from database template
    else
      mail(
        to: staff_email,
        subject: "#{@organization}: New application needs review — #{applicant.display_name}"
      )
    end
  end

  # Remind ED / Associate ED trained staff about stale pending applications.
  def staff_application_reminder(application, staff_email)
    applicant = QueuedMail.applicant_recipient_for(application)
    @user = applicant
    @organization = organization_name
    @application_url = membership_application_url(application)
    @application_age_days = application_age_days(application)
    @submitted_at = application.submitted_at || application.created_at

    extra_vars = {
      application_url: @application_url,
      application_age_days: @application_age_days.to_s,
      submitted_at: @submitted_at.to_date.to_fs(:long)
    }

    if send_from_template('staff_application_reminder', applicant, extra_vars, to: staff_email)
      # Email sent from database template
    else
      mail(
        to: staff_email,
        subject: "#{@organization}: Application overdue for review - #{applicant.display_name}"
      )
    end
  end

  def slack_signup_reminder(user, opts = {})
    @user = user
    @organization = organization_name
    extras = self.class.slack_signup_template_extras(user, now: opts[:now] || Time.current)

    if send_from_template('slack_signup_reminder', user, extras)
      # Email sent from database template
    else
      @slack_link_url = extras[:slack_link_url]
      mail(
        to: @user.email,
        subject: "#{@organization}: Join us on Slack"
      )
    end
  end

  def orientation_reminder(user, opts = {})
    @user = user
    @organization = organization_name
    extras = self.class.orientation_template_extras(user, now: opts[:now] || Time.current)

    if send_from_template('orientation_reminder', user, extras)
      # Email sent from database template
    else
      @days_since_approval = extras[:days_since_approval]
      mail(
        to: @user.email,
        subject: "#{@organization}: Book your building access orientation"
      )
    end
  end

  def lapsed_access_reminder(user, _opts = {})
    @user = user
    @organization = organization_name
    extras = self.class.lapsed_access_template_extras(user)

    if send_from_template('lapsed_access_reminder', user, extras)
      # Email sent from database template
    else
      @access_summary = extras[:access_summary]
      @lapsed_at = extras[:lapsed_at]
      @reactivation_guidance_html = extras[:reactivation_guidance_html]
      @reactivation_guidance_text = extras[:reactivation_guidance_text]
      @profile_url = extras[:profile_url]
      @support_email = extras[:support_email]
      mail(
        to: @user.email,
        subject: "#{@organization}: Your membership has lapsed"
      )
    end
  end

  def application_link_reminder(recipient, opts = {})
    @user = recipient
    @organization = organization_name
    @application_url = opts[:application_url] || opts['application_url']
    @notification_verification_token = opts[:verification_token] || opts['verification_token']

    extra_vars = { application_url: @application_url.to_s }

    if send_from_template('application_link_reminder', recipient, extra_vars, to: recipient.email)
      # Email sent from database template
    else
      mail(
        to: recipient.email,
        subject: "#{@organization}: Complete your membership application"
      )
    end
  end

  # Warns admins when outbound mail to a banned or deceased member was blocked.
  def blocked_recipient_delivery_attempt(admin, details)
    assign_blocked_recipient_delivery_vars(admin, details.symbolize_keys)

    if send_from_template('blocked_recipient_delivery_attempt', admin, blocked_recipient_template_vars, to: admin.email)
      # Email sent from database template
    else
      mail(
        to: admin.email,
        subject: "#{@organization}: Blocked email to #{@membership_state_label.downcase} member"
      )
    end
  end

  def admin_dashboard_urgent_digest(staff, items)
    items = items.map { |item| urgent_digest_item(item) }
    @user = staff
    @organization = organization_name
    @items = items
    @dashboard_url = ENV.fetch('APP_BASE_URL', 'http://localhost:3000').chomp('/')

    extra_vars = {
      urgent_item_count: items.size.to_s,
      urgent_items_html: urgent_items_html(items),
      urgent_items_text: urgent_items_text(items),
      dashboard_url: @dashboard_url
    }

    if send_from_template('admin_dashboard_urgent_digest', staff, extra_vars, to: staff.email)
      # Email sent from database template
    else
      mail(
        to: staff.email,
        subject: "#{@organization}: #{items.size} urgent admin dashboard #{'item'.pluralize(items.size)}"
      )
    end
  end

  MAX_ALERT_ENTRIES_LISTED = 50

  def audit_log_alert(user, source, entry_ids)
    entries = source.audit_log_entries.where(id: entry_ids).newest_first.limit(MAX_ALERT_ENTRIES_LISTED).to_a
    @user = user
    @source = source
    @entries = entries
    @match_count = Array(entry_ids).size
    @organization = organization_name
    @audit_log_url = "#{ENV.fetch('APP_BASE_URL', 'http://localhost:3000').chomp('/')}/audit_log_entries?source=#{source.id}"

    extra_vars = {
      audit_source_name: source.name,
      audit_match_count: @match_count.to_s,
      audit_matches_html: audit_matches_html(entries),
      audit_matches_text: audit_matches_text(entries),
      audit_log_url: @audit_log_url
    }

    return if send_from_template('audit_log_alert', user, extra_vars, to: user.email)

    mail(to: user.email, subject: "#{@organization}: #{@match_count} audit log alert(s) from #{source.name}")
  end

  # Sent to whoever is responsible for an API token: its contact, or a token manager when the
  # contact cannot be reached. Queued with just the token's id, so the details are current
  # when it is delivered.
  def api_token_expiring_soon(user, opts = {})
    token = ApiToken.find_by(id: opts[:api_token_id] || opts['api_token_id'])
    return if token.nil? || user.email.blank?

    @user = user
    @organization = organization_name
    @variables = ApiTokenMailVariables.call(token, recipient: user)
    return if send_from_template('api_token_expiring_soon', user, @variables)

    mail(to: user.email, subject: "#{@organization}: API token \"#{token.name}\" expires soon")
  end

  def credential_expiring_soon(user, opts = {})
    credential_notice('credential_expiring_soon', user, opts, 'Your credential expires soon')
  end

  def credential_expired(user, opts = {})
    credential_notice('credential_expired', user, opts, 'Your credential has expired')
  end

  def credentials_revoked(user, opts = {})
    credential_notice('credentials_revoked', user, opts, 'Your credentials were revoked')
  end

  def message_received(message)
    @message = message
    @sender = message.sender
    @recipient = message.recipient
    @organization = organization_name

    mail(
      to: @recipient.email,
      subject: "#{@organization}: Message from #{@sender.display_name} - #{message.subject}"
    )
  end

  TRAINING_REQUEST_CONTACT_WITHHELD = 'withheld'.freeze

  # Build template variables for a user, merging in action-specific extras.
  # Public class method so QueuedMail can call it for regeneration.
  def self.build_template_variables(user, extra_args = {}, action: nil, **keywords)
    extra_args = extra_args.to_h.merge(keywords)
    vars = base_template_variables(user)
    merge_template_extras!(vars, extra_args, user, action: action)
    vars
  end

  def self.application_link_template_extras(verification)
    url_options = Rails.application.config.action_mailer.default_url_options
    application_url = Rails.application.routes.url_helpers.apply_verify_email_url(
      token: verification.token,
      **url_options
    )
    { application_url: application_url }
  end

  def self.slack_signup_template_extras(user, now: Time.current)
    anchor = user.membership_approved_at
    days = anchor ? ((now - anchor) / 1.day).floor : 0
    link_url = slack_link_url_for_template

    { days_since_approval: days.to_s, slack_link_url: link_url }.merge(slack_link_fragments(link_url))
  end

  # The plain-text template places {{slack_link_text}} immediately before the next sentence, so the
  # trailing blank line is what separates them — and is also what makes the sentence start cleanly
  # at the beginning of a line when Slack is not configured and this is empty. Shared with
  # +EmailTemplate::PreviewVariables+ so the admin preview cannot drift from what is actually sent.
  def self.slack_link_fragments(link_url)
    return { slack_link_html: '', slack_link_text: '' } if link_url.blank?

    {
      slack_link_html: %(<p><a href="#{link_url}">Associate your Slack account</a></p>),
      slack_link_text: "Associate your Slack account: #{link_url}\n\n"
    }
  end

  def self.orientation_template_extras(user, now: Time.current)
    anchor = user.membership_approved_at
    days = anchor ? ((now - anchor) / 1.day).floor : 0
    { days_since_approval: days.to_s }
  end

  # +access_log_ids+ names the visits this reminder speaks for, so the copy describes those rather
  # than guessing from the window. Callers without them fall back to the member's open visits.
  def self.lapsed_access_template_extras(user, access_log_ids: nil, now: Time.current)
    lapsed_at = user.membership_state_entered_at
    guidance = lapsed_access_reactivation_guidance(user)
    {
      access_summary: Reminders::LapsedAccessVisits.summary(user, access_log_ids: access_log_ids, now: now),
      lapsed_at: lapsed_at ? lapsed_at.strftime('%B %d, %Y') : 'recently',
      profile_url: profile_url_for(user),
      support_email: ENV.fetch('EMAIL_SUPPORT_ADDRESS', ENV.fetch('EMAIL_FROM_ADDRESS', 'support@example.com')),
      reactivation_months: MembershipSetting.reactivation_grace_period_months.to_s,
      reactivation_guidance_html: guidance[:html],
      reactivation_guidance_text: guidance[:text]
    }
  end

  def self.lapsed_access_reactivation_guidance(user)
    if user.within_reactivation_grace_period?
      expires_on = user.reactivation_expires_on
      expiry_phrase = expires_on ? " until #{expires_on.strftime('%B %d, %Y')}" : ''
      {
        html: '<strong>You can reactivate without reapplying</strong> by choosing a membership plan on your profile' \
              "#{ERB::Util.html_escape(expiry_phrase)}.",
        text: "You can reactivate without reapplying by choosing a membership plan on your profile#{expiry_phrase}."
      }
    else
      {
        html: '<strong>Your reactivation window has passed.</strong> Please contact the space directly to rejoin — ' \
              'you will need to go through orientation again.',
        text: 'Your reactivation window has passed. Please contact the space directly to rejoin — ' \
              'you will need to go through orientation again.'
      }
    end
  end

  def self.profile_url_for(user)
    url_options = Rails.application.config.action_mailer.default_url_options || {}
    Rails.application.routes.url_helpers.user_url(user, **url_options)
  rescue ArgumentError, ActionController::UrlGenerationError
    base = ENV.fetch('APP_BASE_URL', 'http://localhost:3000').chomp('/')
    "#{base}/users/#{user.to_param}"
  end

  # Members reach both permits and tickets through +member_parking_permits+; the admin
  # +parking_notices+ pages need a privilege they do not hold. Without an id — a mailer called
  # directly rather than through a notice — their parking tab is the closest thing to the notice.
  def self.parking_notice_url_for(user, parking_notice_id)
    return parking_tab_url_for(user) if parking_notice_id.blank?

    url_options = Rails.application.config.action_mailer.default_url_options || {}
    Rails.application.routes.url_helpers.member_parking_permit_url(parking_notice_id, **url_options)
  rescue ArgumentError, ActionController::UrlGenerationError
    base = ENV.fetch('APP_BASE_URL', 'http://localhost:3000').chomp('/')
    "#{base}/member_parking_permits/#{parking_notice_id}"
  end

  def self.parking_tab_url_for(user)
    url_options = Rails.application.config.action_mailer.default_url_options || {}
    Rails.application.routes.url_helpers.user_url(user, tab: 'parking', **url_options)
  rescue ArgumentError, ActionController::UrlGenerationError
    base = ENV.fetch('APP_BASE_URL', 'http://localhost:3000').chomp('/')
    "#{base}/users/#{user.to_param}?tab=parking"
  end

  def self.slack_link_url_for_template
    return '' unless SlackOidcConfig.configured?

    base = ENV.fetch('APP_BASE_URL', 'http://localhost:3000').chomp('/')
    "#{base}#{Rails.application.routes.url_helpers.slack_link_start_path}"
  end

  def self.training_request_contact_fields(user:, share_contact_info:)
    if ActiveModel::Type::Boolean.new.cast(share_contact_info)
      {
        requester_email: user.email.to_s,
        requester_slack: user.slack_handle.to_s
      }
    else
      {
        requester_email: TRAINING_REQUEST_CONTACT_WITHHELD,
        requester_slack: ''
      }
    end
  end

  def self.base_template_variables(user)
    org = ENV.fetch('ORGANIZATION_NAME', 'Member Zone')
    {
      member_name: user.display_name,
      member_email: user.email || 'Not provided',
      member_username: user.username || 'Not set',
      organization_name: org,
      date: Date.current.strftime('%B %d, %Y'),
      app_url: ENV.fetch('APP_BASE_URL', 'http://localhost:3000'),
      cancel_membership_url: Membership::CancellationNoticeCopy.url_for(user)
    }
  end

  def self.merge_template_extras!(vars, extra_args, user, action: nil)
    vars[:days_overdue] = extra_args[:days_overdue] ? " by #{extra_args[:days_overdue]} days" : ''
    vars[:reason] = if extra_args[:reason].present?
                      "<p><strong>Reason:</strong> #{extra_args[:reason]}</p>"
                    else
                      ''
                    end
    vars[:training_topic] = extra_args[:training_topic] if extra_args[:training_topic].present?
    vars[:application_url] = extra_args[:application_url].to_s if extra_args.key?(:application_url)
    merge_training_request_template_keys!(vars, extra_args)
    merge_parking_notice_template_keys!(vars, extra_args, user, action: action)
    merge_slack_signup_template_keys!(vars, extra_args)
    merge_lapsed_access_template_keys!(vars, extra_args)
    merge_training_resource_template_keys!(vars, extra_args)
    vars.merge!(pause_reason_template_vars(extra_args[:pause_reason])) if extra_args.key?(:pause_reason)
    vars.merge!(CredentialMailVariables.call(extra_args)) if CredentialMailVariables.applicable?(extra_args)
    enforcement = TrainingEnforcementMailVariables
    vars.merge!(enforcement.call(extra_args)) if enforcement.applicable?(extra_args)
    vars.merge!(AddOnMailVariables.call(extra_args)) if AddOnMailVariables.applicable?(extra_args)
  end

  # The reason is typed by whoever paused the training, so the HTML copy is escaped.
  def self.pause_reason_template_vars(reason)
    { pause_reason: reason.to_s, pause_reason_html: ERB::Util.html_escape(reason.to_s).to_str }
  end

  def self.merge_training_resource_template_keys!(vars, extra_args)
    %i[update_count updated_topics resource_updates_html resource_updates_text profile_url].each do |key|
      vars[key] = extra_args[key].to_s if extra_args.key?(key)
    end
  end

  def self.merge_lapsed_access_template_keys!(vars, extra_args)
    %i[access_summary lapsed_at profile_url support_email reactivation_months reactivation_guidance_html
       reactivation_guidance_text].each do |key|
      vars[key] = extra_args[key].to_s if extra_args.key?(key)
    end
  end

  def self.merge_training_request_template_keys!(vars, extra_args)
    vars[:requester_name] = extra_args[:requester_name].to_s if extra_args.key?(:requester_name)
    vars[:requester_email] = extra_args[:requester_email].to_s if extra_args.key?(:requester_email)
    vars[:requester_slack] = extra_args[:requester_slack].to_s if extra_args.key?(:requester_slack)
    vars[:recipient_role] = extra_args[:recipient_role].to_s if extra_args.key?(:recipient_role)
    vars[:trainer_names] = extra_args[:trainer_names].to_s if extra_args.key?(:trainer_names)
    vars[:contact_details] = extra_args[:contact_details].to_s if extra_args.key?(:contact_details)
    vars[:contact_details_text] = extra_args[:contact_details_text].to_s if extra_args.key?(:contact_details_text)
    vars[:request_age_days] = extra_args[:request_age_days].to_s if extra_args.key?(:request_age_days)
    vars[:training_request_url] = extra_args[:training_request_url].to_s if extra_args.key?(:training_request_url)
  end

  def self.merge_slack_signup_template_keys!(vars, extra_args)
    vars[:days_since_approval] = extra_args[:days_since_approval].to_s if extra_args.key?(:days_since_approval)
    vars[:slack_link_url] = extra_args[:slack_link_url].to_s if extra_args.key?(:slack_link_url)
    vars[:slack_link_html] = extra_args[:slack_link_html].to_s if extra_args.key?(:slack_link_html)
    vars[:slack_link_text] = extra_args[:slack_link_text].to_s if extra_args.key?(:slack_link_text)
  end

  def self.merge_parking_notice_template_keys!(vars, extra_args, user, action: nil)
    vars[:location] = extra_args[:location].to_s if extra_args.key?(:location)
    vars[:location_detail] = extra_args[:location_detail].to_s if extra_args.key?(:location_detail)
    vars[:description] = extra_args[:description].to_s if extra_args.key?(:description)
    vars[:expires_at] = extra_args[:expires_at].to_s if extra_args.key?(:expires_at)
    vars[:notice_type] = extra_args[:notice_type].to_s if extra_args.key?(:notice_type)
    return unless extra_args.key?(:parking_notice_id) || extra_args.key?(:notice_type)

    vars[:parking_notice_url] = parking_notice_url_for(user, extra_args[:parking_notice_id])
    vars.merge!(parking_clear_marker_variables(extra_args, action))
  end

  # Placeholders, not live links. Delivery swaps them for a token minted at send time.
  def self.parking_clear_marker_variables(extra_args, action)
    args = extra_args.to_h.symbolize_keys
    return {} if args[:parking_notice_id].blank?
    return {} unless ParkingNotices::ClearLink::CLEAR_LINK_MAILER_ACTIONS.include?(action.to_s)

    ParkingNotices::ClearLink.markers
  end

  class << self
    private :base_template_variables, :merge_template_extras!, :merge_training_request_template_keys!,
            :merge_slack_signup_template_keys!, :merge_parking_notice_template_keys!
  end

  private

  def assign_training_resource_update(opts)
    opts = opts.to_h.symbolize_keys
    @update_count = opts[:update_count]
    @updated_topics = opts[:updated_topics]
    @resource_updates_html = opts[:resource_updates_html]
    @resource_updates_text = opts[:resource_updates_text]
    @profile_url = opts[:profile_url]
  end

  def training_resource_update_extras
    { update_count: @update_count, updated_topics: @updated_topics,
      resource_updates_html: @resource_updates_html, resource_updates_text: @resource_updates_text,
      profile_url: @profile_url }
  end

  # Shared by the three credential emails: the template if enabled, otherwise the view named
  # after the action. Values come from +opts+ (plain names, dates and reasons) and never
  # include a secret.
  def credential_notice(template_key, user, opts, subject)
    extras = CredentialMailVariables.call((opts || {}).to_h.symbolize_keys)
    @user = user
    @organization = organization_name
    extras.each { |key, value| instance_variable_set(:"@#{key}", value) }

    return if send_from_template(template_key, user, extras)

    mail(to: user.email, subject: "#{@organization}: #{subject}")
  end

  def assign_training_request_reminder(user, opts)
    @user = user
    @organization = organization_name
    @training_topic = opts[:training_topic]
    @requester_name = opts[:requester_name]
    @requester_email = opts[:requester_email]
    @requester_slack = opts[:requester_slack]
    @trainer_names = opts[:trainer_names]
    @contact_details = opts[:contact_details]
    @contact_details_text = opts[:contact_details_text]
    @request_age_days = opts[:request_age_days]
    @training_request_url = opts[:training_request_url]
  end

  def training_request_reminder_vars
    {
      training_topic: @training_topic, requester_name: @requester_name, requester_email: @requester_email,
      requester_slack: @requester_slack, trainer_names: @trainer_names, contact_details: @contact_details,
      contact_details_text: @contact_details_text,
      request_age_days: @request_age_days, training_request_url: @training_request_url
    }
  end

  def assign_training_requested_instance_vars(user, opts)
    normalized = normalize_training_requested_opts(opts)
    @user = user
    @organization = organization_name
    @training_topic = normalized[:training_topic]
    @requester_name = normalized[:requester_name] || @user.display_name
    @share_contact_info = ActiveModel::Type::Boolean.new.cast(normalized[:share_contact_info])
    contact = self.class.training_request_contact_fields(user: @user, share_contact_info: @share_contact_info)
    @requester_email = normalized.key?(:requester_email) ? normalized[:requester_email].to_s : contact[:requester_email]
    @requester_slack = normalized.key?(:requester_slack) ? normalized[:requester_slack].to_s : contact[:requester_slack]
    @recipient_role = normalized[:recipient_role] || 'trainer'
    @trainer_names = normalized[:trainer_names] || ''
  end

  def training_requested_template_vars
    {
      training_topic: @training_topic,
      requester_name: @requester_name,
      requester_email: @requester_email,
      requester_slack: @requester_slack,
      recipient_role: @recipient_role,
      trainer_names: @trainer_names,
      contact_details: training_requested_contact_block
    }
  end

  def training_requested_contact_block
    lines = ["Email: #{@requester_email}"]
    lines << "Slack: #{@requester_slack}" if @share_contact_info && @requester_slack.present?
    lines.join('<br>')
  end

  def training_requested_to_address(user, opts)
    normalized = normalize_training_requested_opts(opts)
    normalized[:to] || user.email
  end

  def normalize_training_requested_opts(opts)
    opts.to_h.deep_symbolize_keys
  end

  def send_from_template(template_key, user, extra_variables = {}, mail_options = {})
    template = EmailTemplate.find_enabled(template_key)
    return false unless template

    variables = build_variables(user).merge(extra_variables)
    rendered = template.render(variables)

    to_address = mail_options[:to] || user.email
    return false if to_address.blank?

    mail(to: to_address, subject: rendered[:subject]) do |format|
      format.html { render html: rendered[:body_html].html_safe, layout: 'mailer' }
      format.text { render plain: plain_text_email_body(rendered[:body_text]) }
    end

    true
  end

  def build_variables(user)
    {
      member_name: user.display_name,
      member_email: user.email || 'Not provided',
      member_username: user.username || 'Not set',
      organization_name: organization_name,
      date: Date.current.strftime('%B %d, %Y'),
      app_url: ENV.fetch('APP_BASE_URL', 'http://localhost:3000'),
      support_email: support_email,
      reactivation_months: MembershipSetting.reactivation_grace_period_months
    }
  end

  def membership_applications_fallback_url
    membership_applications_url
  rescue ArgumentError, ActionController::UrlGenerationError
    base = ENV.fetch('APP_BASE_URL', 'http://localhost:3000').chomp('/')
    "#{base}/membership_applications"
  end

  def application_age_days(application)
    start_at = application.submitted_at || application.created_at
    ((Time.current - start_at) / 1.day).floor
  end

  def audit_matches_html(entries)
    rows = entries.map do |entry|
      when_text = ERB::Util.html_escape(l(entry.occurred_at, format: :long))
      "<li><strong>#{when_text}</strong><br>#{ERB::Util.html_escape(entry.message.truncate(500))}</li>"
    end
    "<ul>#{rows.join}</ul>"
  end

  def audit_matches_text(entries)
    entries.map { |entry| "- #{l(entry.occurred_at, format: :long)}\n  #{entry.message.truncate(500)}" }.join("\n\n")
  end

  def urgent_items_html(items)
    rows = items.map do |item|
      title = ERB::Util.html_escape(item.title)
      detail = ERB::Util.html_escape(item.detail.to_s)
      url = ERB::Util.html_escape(item.url)
      detail_html = detail.present? ? "<br><span>#{detail}</span>" : ''
      %(<li><strong>#{title}</strong>#{detail_html}<br><a href="#{url}">Open in Member Zone</a></li>)
    end
    "<ul>#{rows.join}</ul>"
  end

  def urgent_items_text(items)
    items.map do |item|
      lines = ["- #{item.title}"]
      lines << "  #{item.detail}" if item.detail.present?
      lines << "  #{item.url}"
      lines.join("\n")
    end.join("\n\n")
  end

  def urgent_digest_item(item)
    return item if item.respond_to?(:title)

    UrgentDigestItem.new(
      item[:title] || item['title'],
      item[:detail] || item['detail'],
      item[:url] || item['url']
    )
  end

  def assign_blocked_recipient_delivery_vars(admin, details)
    recipient = details[:recipient]
    queued_mail = details[:queued_mail]
    @user = admin
    @organization = organization_name
    @recipient_name = recipient&.display_name || 'Unknown member'
    @delivery_to = details[:delivery_to].presence || recipient&.email || 'Unknown'
    @membership_state_label = membership_state_label_for(recipient)
    @blocked_subject = details[:subject].presence || 'Unknown subject'
    @mailer_action = details[:mailer_action].presence || 'unknown'
    @mailer_class = details[:mailer_class]
    @queued_mail_url = queued_mail_url_for(queued_mail)
  end

  def blocked_recipient_template_vars
    {
      recipient_name: @recipient_name,
      delivery_to: @delivery_to,
      membership_state_label: @membership_state_label,
      blocked_subject: @blocked_subject,
      mailer_action: @mailer_action,
      mailer_class: @mailer_class.to_s,
      queued_mail_url: @queued_mail_url.to_s
    }
  end

  def membership_state_label_for(user)
    return 'Banned or deceased' if user.blank?

    MailRecipientGuard::MEMBERSHIP_STATE_LABELS.fetch(user.membership_state, user.membership_state.humanize)
  end

  def queued_mail_url_for(queued_mail)
    return if queued_mail.blank?

    queued_mail_url(queued_mail)
  rescue ArgumentError, ActionController::UrlGenerationError
    base = ENV.fetch('APP_BASE_URL', 'http://localhost:3000').chomp('/')
    "#{base}/queued_mails/#{queued_mail.id}"
  end

  def send_parking_permit_device_mail(template_key, user, opts)
    @user = user
    @organization = organization_name
    @template_key = template_key
    vars = parking_permit_device_vars(user, opts)
    vars.each { |name, value| instance_variable_set(:"@#{name}", value) }
    return if send_from_template(template_key, user, vars)

    mail(to: @user.email, subject: "#{@organization}: #{PARKING_PERMIT_DEVICE_SUBJECTS[template_key]}",
         template_name: 'parking_permit_device_notice')
  end

  def parking_permit_device_vars(user, opts)
    opts = opts.to_h.symbolize_keys
    {
      permit_form_url: opts[:permit_form_url].to_s,
      permit_form_expires_at: opts[:permit_form_expires_at].to_s,
      permit_expires_at: opts[:permit_expires_at].to_s,
      device_name: opts[:device_name].presence || 'an access control device',
      parking_notice_url: self.class.parking_notice_url_for(user, opts[:parking_notice_id])
    }
  end

  def send_parking_notice_mail(template_key, user, opts = {})
    @user = user
    @organization = organization_name
    extra_vars = assign_parking_notice_vars(user, opts, template_key)

    subject_label = template_key.humanize.titleize
    if send_from_template(template_key, user, extra_vars)
      # Email sent from database template
    else
      mail(
        to: @user.email,
        subject: "#{@organization}: #{subject_label}"
      )
    end
  end

  # Returns the template variables, and mirrors them onto instance variables for the fallback views.
  def assign_parking_notice_vars(user, opts, template_key)
    vars = parking_notice_template_vars(user, opts, template_key)
    PARKING_NOTICE_IVARS.each { |key| instance_variable_set(:"@#{key}", vars[key]) }
    vars
  end

  def parking_notice_template_vars(user, opts, template_key)
    opts = opts.to_h.symbolize_keys
    {
      location: opts[:location].to_s,
      location_detail: opts[:location_detail].to_s,
      description: opts[:description].to_s,
      expires_at: opts[:expires_at].to_s,
      notice_type: opts[:notice_type].to_s,
      parking_notice_url: self.class.parking_notice_url_for(user, opts[:parking_notice_id])
    }.merge(self.class.parking_clear_marker_variables(opts, template_key))
  end
end
