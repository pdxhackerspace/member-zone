require 'test_helper'

module ParkingNotices
  class ClearLinkTest < ActiveSupport::TestCase
    setup do
      @notice = parking_notices(:active_permit)
      @member = users(:one)
      @now = Time.zone.local(2026, 12, 10, 9, 30, 0)
    end

    test 'builds a url whose token resolves to that membership' do
      travel_to @now do
        fragment = ClearLink.for(
          notice: @notice, user: @member, action: 'parking_permit_expired', now: Time.current
        )
        membership = ParkingNoticeMember.find_by_token_for(:email_clearance, token_from(fragment.url))

        assert_equal @notice.id, membership.parking_notice_id
        assert_equal @member.id, membership.user_id
      end
    end

    test 'the deadline is the minted expiry in the application time zone' do
      fragment = fragment_at(@now)
      expected = (@now + ParkingNoticeMember::EMAIL_CLEARANCE_TTL).strftime(ClearLink::DEADLINE_FORMAT)

      assert_equal expected, fragment.deadline_text
      assert_includes fragment.deadline_text, (@now + 24.hours).strftime('%Z')
    end

    test 'a notice that needs staff clearance asks for it instead of clearing' do
      @notice.update!(requires_admin_clearance: true)
      fragment = fragment_at(@now)

      assert_equal 'Request clearance', fragment.label
      assert_includes fragment.html, '>Request clearance</a>'
      assert_not_includes fragment.html, 'Clear this permit</a>'
      assert_includes fragment.html, 'request clearance from your parking tab'
      assert_not_includes fragment.html, 'clear it from your parking tab'
    end

    test 'is nil when the notice is cleared or the recipient is not on it' do
      assert_nil ClearLink.for(notice: parking_notices(:cleared_permit), user: @member, action: 'parking_permit_issued')
      assert_nil ClearLink.for(notice: @notice, user: users(:two), action: 'parking_permit_issued')
    end

    test 'issued copy leads in and a reminder does not' do
      issued = fragment_at(@now, action: 'parking_permit_issued')
      reminder = fragment_at(@now, action: 'parking_permit_expired')

      assert_includes CGI.unescapeHTML(issued.html), "Once you've moved it, you can clear this permit here."
      assert_includes issued.text, "Once you've moved it, you can clear this permit here."
      assert_not_includes CGI.unescapeHTML(reminder.html), "Once you've moved it"
      assert_not_includes reminder.text, "Once you've moved it"
    end

    test 'stamp leaves a body without markers byte-identical' do
      body = '<p>Leave me alone</p>'
      mail = QueuedMail.new(mailer_action: 'application_received', recipient: @member)

      assert_equal body, ClearLink.stamp(body, queued_mail: mail, format: :html)
    end

    test 'stamp empties the markers when the recipient cannot clear' do
      mail = queued_mail_for(parking_notices(:cleared_permit), 'parking_permit_issued')
      body = "#{ClearLink::HTML_MARKER}#{ClearLink::URL_MARKER}"

      assert_equal '', ClearLink.stamp(body, queued_mail: mail, format: :html, now: @now)
    end

    test 'the button escapes the url and the label' do
      html = ClearLink.button(url: 'https://example.com/?a=1&b=2', label: 'Clear <b>')

      assert_includes html, 'https://example.com/?a=1&amp;b=2'
      assert_includes html, 'Clear &lt;b&gt;'
      assert_not_includes html, 'Clear <b>'
    end

    test 'preview substitutes a sample and does not mint a token' do
      body = "Go #{ClearLink::URL_MARKER} until #{ClearLink::DEADLINE_MARKER}"
      mail = queued_mail_for(@notice, 'parking_permit_expired')
      stamped = ClearLink.stamp(body, queued_mail: mail, format: :text, preview: true)

      assert_includes stamped, '/parking_clear/preview'
      assert_includes stamped, ClearLink::PREVIEW_DEADLINE
      assert_nil ParkingNoticeMember.find_by_token_for(:email_clearance, 'preview')
    end

    private

    def fragment_at(now, action: 'parking_permit_expired')
      travel_to now do
        ClearLink.for(notice: @notice, user: @member, action: action, now: Time.current)
      end
    end

    def queued_mail_for(notice, action)
      QueuedMail.new(
        mailer_action: action, recipient: @member,
        mailer_args: { 'parking_notice_id' => notice.id }
      )
    end

    def token_from(url)
      Rack::Utils.unescape_path(url.to_s.split('/').last.to_s)
    end
  end
end
