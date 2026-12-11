module ParkingNotices
  # The clear button in the issued email and the four parking reminders.
  #
  # The queued body stores markers. The real URL is written in when the message is sent, so a
  # message that waits for review still has a full 24 hours when it goes out. A body with no
  # markers is left untouched.
  class ClearLink
    MARKER_PREFIX = '%%MZ_PARKING_CLEAR'.freeze
    HTML_MARKER = '%%MZ_PARKING_CLEAR_HTML%%'.freeze
    TEXT_MARKER = '%%MZ_PARKING_CLEAR_TEXT%%'.freeze
    URL_MARKER = '%%MZ_PARKING_CLEAR_URL%%'.freeze
    DEADLINE_MARKER = '%%MZ_PARKING_CLEAR_DEADLINE%%'.freeze
    PREVIEW_DEADLINE = '24 hours after this is sent'.freeze
    DEADLINE_FORMAT = '%B %-d, %Y at %-l:%M %p %Z'.freeze
    BUTTON_STYLE = [
      'display:inline-block;padding:8px 14px;background:#0d6efd;color:#ffffff;',
      'text-decoration:none;border-radius:4px;'
    ].join.freeze

    ISSUED_ACTIONS = %w[parking_permit_issued parking_ticket_issued].freeze
    CLEAR_LINK_MAILER_ACTIONS = (ISSUED_ACTIONS + Reminders::ParkingNoticeEligibility::REMINDER_MAILER_ACTIONS).freeze

    Fragment = Data.define(:url, :expires_at, :deadline_text, :label, :html, :text)

    def self.markers
      {
        parking_clear_html: HTML_MARKER,
        parking_clear_text: TEXT_MARKER,
        parking_clear_url: URL_MARKER,
        parking_clear_deadline: DEADLINE_MARKER
      }
    end

    def self.for(notice:, user:, action:, now: Time.current)
      Builder.new(notice, user, action, now).fragment
    end

    def self.button(url:, label:)
      %(<a href="#{escape(url)}" style="#{BUTTON_STYLE}">#{escape(label)}</a>)
    end

    def self.escape(value)
      ERB::Util.html_escape(value.to_s).to_str
    end

    def self.stamp(body, queued_mail:, format:, now: Time.current, preview: false)
      ClearLinkStamp.call(body, queued_mail: queued_mail, format: format, now: now, preview: preview)
    end

    def self.preview_url
      "#{ENV.fetch('APP_BASE_URL', 'http://localhost:3000').chomp('/')}/parking_clear/preview"
    end

    # Builds one recipient's button. Nil when there is nothing for them to press: the notice
    # is already cleared, or they are no longer on it.
    class Builder
      def initialize(notice, user, action, now)
        @notice = notice
        @user = user
        @action = action.to_s
        @now = now
      end

      def fragment
        return if membership.nil? || @notice.cleared?

        ClearLink::Fragment.new(
          url: clearance_url, expires_at: expires_at, deadline_text: deadline_text,
          label: label, html: html_block, text: text_block
        )
      end

      private

      def membership
        return @membership if defined?(@membership)

        @membership = ParkingNoticeMember.find_by(parking_notice_id: @notice.id, user_id: @user.id)
      end

      def expires_at
        @expires_at ||= @now + ParkingNoticeMember::EMAIL_CLEARANCE_TTL
      end

      def deadline_text
        expires_at.in_time_zone.strftime(ClearLink::DEADLINE_FORMAT)
      end

      def label
        clearable? ? "Clear this #{@notice.notice_type}" : 'Request clearance'
      end

      def clearable?
        @notice.clearable_by?(@user)
      end

      def lead_in
        return unless ClearLink::ISSUED_ACTIONS.include?(@action) && clearable?

        "Once you've moved it, you can clear this #{@notice.notice_type} here."
      end

      def html_block
        [lead_paragraph, button_paragraph, warning_html].compact.join("\n")
      end

      def text_block
        [lead_in, "#{label}: #{clearance_url}", warning_text].compact.join("\n")
      end

      def lead_paragraph
        return if lead_in.blank?

        "<p>#{ClearLink.escape(lead_in)}</p>"
      end

      def button_paragraph
        "<p>#{ClearLink.button(url: clearance_url, label: label)}</p>"
      end

      def warning_html
        '<p><strong>This button works until ' \
          "#{ClearLink.escape(deadline_text)}.</strong> It opens a page where you confirm. " \
          "It does not sign you in. After that, #{warning_follow_up} #{profile_link}.</p>"
      end

      def warning_text
        'This button works until ' \
          "#{deadline_text}. It opens a page where you confirm. It does not sign you in. " \
          "After that, #{warning_follow_up} #{profile_label} #{profile_url}"
      end

      def warning_follow_up
        clearable? ? 'clear it from your parking tab:' : 'request clearance from your parking tab:'
      end

      def profile_link
        %(<a href="#{ClearLink.escape(profile_url)}"><em>#{ClearLink.escape(profile_label)}</em></a>)
      end

      def profile_label
        @notice.permit? ? 'View your parking permit' : 'View this parking ticket'
      end

      def profile_url
        @profile_url ||= MemberMailer.parking_notice_url_for(@user, @notice.id)
      end

      def clearance_url
        @clearance_url ||= begin
          token = membership.generate_token_for(:email_clearance)
          options = Rails.application.config.action_mailer.default_url_options || {}
          Rails.application.routes.url_helpers.parking_clearance_url(token, **options.symbolize_keys)
        end
      end
    end
  end
end
