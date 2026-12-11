# frozen_string_literal: true

require 'test_helper'

class MemberMailerTest < ActionMailer::TestCase
  class FailingDelivery
    def initialize(_settings = {}); end

    def deliver!(_mail)
      raise 'smtp down'
    end
  end

  test 'admin_new_application includes application URL in body when provided' do
    EmailTemplate.where(key: 'admin_new_application').update_all(enabled: false)

    applicant = users(:one)
    url = 'https://www.example.com/membership_applications/4242'

    email = nil
    assert_difference 'MailLogEntry.count', 1 do
      email = MemberMailer.admin_new_application(applicant, 'ops@example.com', application_url: url).deliver_now
    end

    entry = MailLogEntry.order(:created_at).last
    assert_nil entry.queued_mail_id
    assert_equal 'ops@example.com', entry.delivery_to
    assert entry.delivery_subject.present?
    assert_includes entry.delivery_body_html, url

    assert_includes email.html_part.body.to_s, url
    text = email.text_part ? email.text_part.body.to_s : email.body.to_s
    assert_includes text, url
  end

  test 'training_requested withholds email and slack when contact not shared' do
    EmailTemplate.where(key: 'training_requested').update_all(enabled: false)

    member = users(:one)
    trainer = users(:two)
    email = MemberMailer.training_requested(
      trainer,
      training_topic: 'Laser Cutter',
      requester_name: member.display_name,
      share_contact_info: false,
      recipient_role: 'trainer',
      trainer_names: 'Trainer One'
    ).deliver_now

    html = email.html_part.body.to_s
    text = email.text_part.body.to_s
    assert_includes html, 'withheld'
    assert_not_includes html, member.email
    assert_not_includes html, 'Slack:'
    assert_includes text, 'Email: withheld'
    assert_not_includes text, member.email
  end

  test 'training_requested includes slack handle when contact shared' do
    EmailTemplate.where(key: 'training_requested').update_all(enabled: false)

    member = users(:one)
    member.update!(slack_handle: 'laser-trainee')
    trainer = users(:two)
    email = MemberMailer.training_requested(
      trainer,
      training_topic: 'Laser Cutter',
      requester_name: member.display_name,
      requester_email: member.email,
      requester_slack: 'laser-trainee',
      share_contact_info: true,
      recipient_role: 'trainer',
      trainer_names: 'Trainer One'
    ).deliver_now

    html = email.html_part.body.to_s
    assert_includes html, member.email
    assert_includes html, 'laser-trainee'
  end

  test 'a direct delivery the mail server refuses is parked in the mail queue for retry' do
    original_cache = Rails.cache
    Rails.cache = ActiveSupport::Cache.lookup_store(:memory_store)
    Rails.cache.clear
    ActionMailer::Base.add_delivery_method :member_zone_failure, FailingDelivery
    original_delivery_method = ActionMailer::Base.delivery_method
    ActionMailer::Base.delivery_method = :member_zone_failure

    sent_verification_mail_count = lambda {
      MailLogEntry.where(event: 'sent', delivery_action: 'application_email_verification').count
    }

    # Nothing raises: the message is durable in the queue, so letting the exception escape would
    # only hand it to the mailer job's own retries, which would send it again on their own schedule.
    assert_no_difference sent_verification_mail_count do
      assert_difference -> { QueuedMail.failed.count }, 1 do
        MemberMailer.application_email_verification(
          'applicant@example.com',
          verification_url: 'https://example.com/verify',
          expires_in: '24 hours'
        ).deliver_now
      end
    end

    queued = QueuedMail.failed.newest_first.first
    assert_equal 'applicant@example.com', queued.to
    assert_equal 'application_email_verification', queued.mailer_action
    assert_predicate queued, :approved?
    assert_predicate queued, :delivery_failed?
    assert_match(/smtp down/, queued.last_error)
    assert_includes queued.body_html, 'https://example.com/verify'

    entry = queued.mail_log_entries.find_by(event: 'created')
    assert_match(/smtp down/, entry.details)
    assert_equal 1, MailerDeliveryMonitor.recent_failures.size
    assert_match(/smtp down/, MailerDeliveryMonitor.recent_failures.last['message'])
  ensure
    Rails.cache = original_cache if defined?(original_cache)
    ActionMailer::Base.delivery_method = original_delivery_method if defined?(original_delivery_method)
  end

  # Applicant-facing mailers set @user to an +ApplicantMailRecipient+ stand-in rather than a User,
  # because no User record exists yet. Handing that to the association would refuse the record,
  # which reads as a failed capture and puts the message back on the Sidekiq retry this replaces.
  test 'a failed delivery is captured even when the mailer has no User to point at' do
    ActionMailer::Base.add_delivery_method :member_zone_applicant_failure, FailingDelivery
    original_delivery_method = ActionMailer::Base.delivery_method
    ActionMailer::Base.delivery_method = :member_zone_applicant_failure
    application = MembershipApplication.create!(email: 'applicant-standin@example.com', status: 'submitted')

    assert_difference -> { QueuedMail.failed.count }, 1 do
      MemberMailer.staff_new_application(application, 'director@example.com').deliver_now
    end

    queued = QueuedMail.failed.newest_first.first

    assert_equal 'director@example.com', queued.to
    assert_equal 'staff_new_application', queued.mailer_action
    assert_nil queued.recipient, 'an applicant stand-in is not a User and must not be stored as one'
    assert_match(/smtp down/, queued.last_error)
  ensure
    ActionMailer::Base.delivery_method = original_delivery_method if defined?(original_delivery_method)
  end

  test 'slack signup template omits self-link copy when OIDC is unavailable' do
    template = EmailTemplate.create!(
      key: 'slack_signup_nag_test',
      name: 'Slack Signup Test',
      subject: 'Join Slack',
      body_html: EmailTemplate::DEFAULT_TEMPLATES.fetch('slack_signup_reminder')[:body_html],
      body_text: EmailTemplate::DEFAULT_TEMPLATES.fetch('slack_signup_reminder')[:body_text],
      enabled: true
    )

    original_oidc = Rails.application.config.x.slack_oidc
    Rails.application.config.x.slack_oidc = ActiveSupport::InheritableOptions.new(
      client_id: nil,
      client_secret: nil,
      team_id: nil
    )

    user = users(:one)
    variables = MemberMailer.build_template_variables(user, MemberMailer.slack_signup_template_extras(user))
    rendered = template.render(variables)

    assert_not_includes rendered[:body_html], 'href=""'
    assert_not_includes rendered[:body_html], 'Associate your Slack account'
    assert_includes rendered[:body_html], 'ask an admin for an invite'
    assert_not_includes rendered[:body_text], 'Associate your Slack account:'
  ensure
    Rails.application.config.x.slack_oidc = original_oidc
    template&.destroy
  end

  test 'slack signup template includes self-link copy when OIDC is configured' do
    template = EmailTemplate.create!(
      key: 'slack_signup_nag_test',
      name: 'Slack Signup Test',
      subject: 'Join Slack',
      body_html: EmailTemplate::DEFAULT_TEMPLATES.fetch('slack_signup_reminder')[:body_html],
      body_text: EmailTemplate::DEFAULT_TEMPLATES.fetch('slack_signup_reminder')[:body_text],
      enabled: true
    )

    original_oidc = Rails.application.config.x.slack_oidc
    Rails.application.config.x.slack_oidc = ActiveSupport::InheritableOptions.new(
      client_id: 'client-id',
      client_secret: 'client-secret',
      team_id: 'T123'
    )

    user = users(:one)
    variables = MemberMailer.build_template_variables(user, MemberMailer.slack_signup_template_extras(user))
    rendered = template.render(variables)

    assert_includes rendered[:body_html], 'Associate your Slack account'
    assert_includes rendered[:body_html], '/slack/link'
    assert_includes rendered[:body_text], 'Associate your Slack account:'
  ensure
    Rails.application.config.x.slack_oidc = original_oidc
    template&.destroy
  end

  test 'lapsed_access_reminder renders fallback views when template is disabled' do
    user = lapsed_member_for_fallback_views

    travel_to Time.zone.local(2026, 9, 5, 8, 0, 0) do
      AccessLog.create!(user: user, logged_at: 20.hours.ago, name: user.display_name, action: 'opened')
      email = MemberMailer.lapsed_access_reminder(user).deliver_now

      assert_equal [user.email], email.to
      assert_includes email.subject, 'Your membership has lapsed'
      assert_includes email.html_part.body.to_s, 'facilities yesterday'
      assert_includes email.text_part.body.to_s, 'facilities yesterday'
    end
  end

  # The copy used to say "yesterday" unconditionally, which a visit earlier the same morning and
  # a widened lookback window both contradict.
  test 'lapsed_access_reminder describes the visits rather than assuming yesterday' do
    user = lapsed_member_for_fallback_views

    travel_to Time.zone.local(2026, 9, 5, 8, 0, 0) do
      AccessLog.create!(user: user, logged_at: 2.hours.ago, name: user.display_name, action: 'opened')
      AccessLog.create!(user: user, logged_at: 30.minutes.ago, name: user.display_name, action: 'opened')
      email = MemberMailer.lapsed_access_reminder(user).deliver_now

      assert_includes email.html_part.body.to_s, 'facilities 2 times today'
      assert_includes email.text_part.body.to_s, 'facilities 2 times today'
    end
  end

  test 'parking_permit_issued links to the notice the member can open' do
    EmailTemplate.where(key: 'parking_permit_issued').delete_all
    notice = parking_notices(:active_permit)

    mail = MemberMailer.parking_permit_issued(notice.members.first, **parking_notice_opts(notice))

    html = mail.html_part&.body&.decoded || mail.body.decoded
    assert_includes html, "http://www.example.com/member_parking_permits/#{notice.id}"
    assert_includes html, 'View your parking permit'
  end

  test 'parking_ticket_expired links to the notice the member can open' do
    EmailTemplate.where(key: 'parking_ticket_expired').delete_all
    notice = parking_notices(:expired_ticket)

    mail = MemberMailer.parking_ticket_expired(notice.members.first, **parking_notice_opts(notice))

    html = mail.html_part&.body&.decoded || mail.body.decoded
    assert_includes html, "http://www.example.com/member_parking_permits/#{notice.id}"
    assert_includes html, 'View this parking ticket'
  end

  # The link has to reach the member through the notice id the queued message carries, since that is
  # the only route into a template body an admin has edited.
  test 'parking notice template variables carry the member-facing notice link' do
    notice = parking_notices(:active_permit)

    variables = MemberMailer.build_template_variables(notice.members.first, parking_notice_opts(notice))

    assert_equal "http://www.example.com/member_parking_permits/#{notice.id}", variables[:parking_notice_url]
  end

  test 'parking issued and reminder mail renders a clear-link marker' do
    notice = parking_notices(:active_permit)
    user = notice.members.first
    opts = parking_notice_opts(notice)

    ParkingNotices::ClearLink::CLEAR_LINK_MAILER_ACTIONS.each do |action|
      assert_clear_marker action, user, opts, template: true
    end
    EmailTemplate.where(key: ParkingNotices::ClearLink::CLEAR_LINK_MAILER_ACTIONS).delete_all
    ParkingNotices::ClearLink::CLEAR_LINK_MAILER_ACTIONS.each do |action|
      assert_clear_marker action, user, opts, template: false
    end
  end

  test 'issued clear copy leads in and a reminder does not' do
    notice = parking_notices(:active_permit)
    user = notice.members.first
    issued = ParkingNotices::ClearLink.for(notice: notice, user: user, action: 'parking_permit_issued')
    reminder = ParkingNotices::ClearLink.for(notice: notice, user: user, action: 'parking_permit_expired')

    assert_includes CGI.unescapeHTML(issued.html), "Once you've moved it"
    assert_not_includes CGI.unescapeHTML(reminder.html), "Once you've moved it"
  end

  test 'device parking emails do not carry a clear link' do
    user = users(:one)
    notice = parking_notices(:active_permit)
    opts = device_opts(notice)

    %w[parking_permit_blank_issued parking_permit_form_link parking_permit_details_reminder].each do |action|
      EmailTemplate.where(key: action).delete_all
      html = mail_html(MemberMailer.public_send(action, user, **opts))
      assert_not_includes html, 'MZ_PARKING_CLEAR', action
    end
  end

  # A queued message from before the link existed, or a mailer called by hand, names no notice. The
  # member's parking tab lists them all rather than leaving an empty href in the body.
  test 'parking notice link falls back to the parking tab when no notice is named' do
    user = users(:one)

    variables = MemberMailer.build_template_variables(user, notice_type: 'Permit')

    assert_includes variables[:parking_notice_url], "/users/#{user.to_param}"
    assert_includes variables[:parking_notice_url], 'tab=parking'
  end

  private

  def assert_clear_marker(action, user, opts, template:)
    if template
      EmailTemplate.where(key: action).delete_all
      create_clear_template(action)
    end
    html = mail_html(MemberMailer.public_send(action, user, **opts))
    assert_includes html, ParkingNotices::ClearLink::HTML_MARKER, action
  end

  def create_clear_template(action)
    EmailTemplate.create!(
      key: action, name: action, subject: 'Notice', enabled: true,
      body_html: '<p>{{parking_clear_html}}</p>', body_text: '{{parking_clear_text}}'
    )
  end

  def mail_html(mail)
    mail.html_part&.body&.decoded || mail.body.decoded
  end

  def device_opts(notice)
    {
      permit_form_url: 'http://www.example.com/form', permit_form_expires_at: 'soon',
      permit_expires_at: 'later', device_name: 'Kiosk', parking_notice_id: notice.id
    }
  end

  def parking_notice_opts(notice)
    {
      location: notice.location_display,
      location_detail: notice.location_detail.to_s,
      description: notice.description,
      expires_at: notice.expires_at.strftime('%B %d, %Y'),
      notice_type: notice.notice_type_display,
      parking_notice_id: notice.id
    }
  end

  # A fresh member rather than a fixture, whose own access logs would be mistaken for the visits
  # under test.
  def lapsed_member_for_fallback_views
    EmailTemplate.where(key: 'lapsed_access_reminder').update_all(enabled: false)
    User.create!(
      email: 'lapsed-fallback@example.com',
      full_name: 'Lapsed Fallback User',
      service_account: false,
      membership_state: 'inactive_member',
      payment_type: 'unknown',
      last_payment_date: 30.days.ago.to_date
    ).tap { |user| user.update_columns(membership_state_entered_at: 45.days.ago) }
  end
end
