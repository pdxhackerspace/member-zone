# frozen_string_literal: true

require 'test_helper'

class QueuedMailMailerTest < ActionMailer::TestCase
  test 'deliver_queued does not create a direct-only mail log entry' do
    qm = queued_mails(:pending_mail)
    assert_no_difference(-> { MailLogEntry.where(queued_mail_id: nil).count }) do
      QueuedMailMailer.deliver_queued(qm).deliver_now
    end
  end

  test 'a queued reminder is stamped at delivery and the stored body keeps its markers' do
    notice = parking_notices(:active_permit)
    enqueued_at = Time.zone.local(2026, 12, 7, 9, 30, 0)
    mail = queue_marked_reminder(notice, enqueued_at)
    delivered_at = enqueued_at + 3.days

    body = deliver_at(mail, delivered_at)

    assert_includes body, '/parking_clear/'
    assert_not_includes body, ParkingNotices::ClearLink::HTML_MARKER
    assert_includes body, deadline_text(delivered_at)
    assert_includes mail.reload.body_html, ParkingNotices::ClearLink::HTML_MARKER
    assert_not_includes mail.body_html, '/parking_clear/'
    membership = ParkingNoticeMember.find_by_token_for(:email_clearance, token_from(body))
    assert_equal notice.id, membership.parking_notice_id
    assert_equal users(:one).id, membership.user_id
  end

  test 'mail without clear markers is delivered unchanged' do
    qm = queued_mails(:pending_mail)
    original = qm.body_html

    message = QueuedMailMailer.deliver_queued(qm).deliver_now
    body = message.html_part&.body&.decoded || message.body.decoded

    assert_equal original, qm.reload.body_html
    assert_includes body, 'Hello Example User One'
    assert_not_includes body, 'parking_clear'
  end

  private

  def queue_marked_reminder(notice, at)
    travel_to at do
      QueuedMail.create!(
        to: users(:one).email, subject: 'Permit expired', reason: 'Reminder', status: 'approved',
        mailer_action: 'parking_permit_expired', recipient: users(:one),
        mailer_args: { 'parking_notice_id' => notice.id },
        body_html: "<p>#{ParkingNotices::ClearLink::HTML_MARKER}</p>",
        body_text: ParkingNotices::ClearLink::TEXT_MARKER
      )
    end
  end

  def deliver_at(mail, at)
    travel_to at do
      QueuedMailMailer.deliver_queued(mail).deliver_now.html_part.body.decoded
    end
  end

  def deadline_text(at)
    (at + ParkingNoticeMember::EMAIL_CLEARANCE_TTL).strftime(ParkingNotices::ClearLink::DEADLINE_FORMAT)
  end

  def token_from(body)
    Rack::Utils.unescape_path(body[%r{parking_clear/([^"'\s<]+)}, 1].to_s)
  end
end
