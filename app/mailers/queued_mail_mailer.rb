class QueuedMailMailer < ApplicationMailer
  skip_after_action :set_member_zone_mail_trace_headers
  # The message being delivered is already a queue record, so capturing the failure would queue a
  # second copy of something already in the queue.
  skips_mail_queue_capture
  after_action :mark_skip_duplicate_mail_log

  def deliver_queued(queued_mail)
    @queued_mail = queued_mail
    @notification_mailer_action = queued_mail.mailer_action
    @notification_recipient_user = queued_mail.recipient
    # Stamp a copy for this attempt. The stored row keeps the markers, so a retry mints a new link
    # and the mail log never holds a live token.
    @body_html = ParkingNotices::ClearLink.stamp(queued_mail.body_html, queued_mail: queued_mail, format: :html)
    @body_text = ParkingNotices::ClearLink.stamp(queued_mail.body_text, queued_mail: queued_mail, format: :text)
    assign_queued_notification_footer(queued_mail)

    mail(to: queued_mail.to, subject: queued_mail.subject) do |format|
      if queued_mail.pre_rendered_mail_body?
        format.html { render html: @body_html.html_safe, layout: false }
        plain = @body_text.presence || plain_text_email_body(nil)
      else
        format.html { render html: @body_html.html_safe, layout: 'mailer' }
        plain = plain_text_email_body(@body_text)
      end
      format.text { render plain: plain } if plain.present?
    end
  end

  private

  def assign_notification_footer_context
    # Footer is assigned from queued mail metadata in +deliver_queued+.
  end

  def assign_queued_notification_footer(queued_mail)
    @notification_footer = Notifications::DeliveryGate.footer_for(
      mailer_action: queued_mail.mailer_action,
      user: queued_mail.recipient,
      email: queued_mail.to,
      verification_token: queued_mail.application_verification_token
    )
  end

  # +QueuedMail#deliver_now!+ writes the log entry for a successful delivery against the queue
  # record, so letting +ApplicationMailer+ write one too would double it up.
  def mark_skip_duplicate_mail_log
    headers['X-MemberZone-Skip-MailLog'] = '1'
  end
end
