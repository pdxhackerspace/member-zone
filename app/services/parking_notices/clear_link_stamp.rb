module ParkingNotices
  # Swaps the clear-link markers in a message body for a freshly minted link, or for a sample
  # when an admin is previewing a message that has not been sent.
  class ClearLinkStamp
    def self.call(body, queued_mail:, format:, now: Time.current, preview: false)
      new(body, queued_mail, format, now, preview).call
    end

    def initialize(body, queued_mail, format, now, preview)
      @body = body.to_s
      @queued_mail = queued_mail
      @format = format.to_sym
      @now = now
      @preview = preview
    end

    def call
      raise ArgumentError, "unknown format: #{@format}" unless %i[html text].include?(@format)
      return @body unless @body.include?(ClearLink::MARKER_PREFIX)

      replacements.reduce(@body) { |stamped, (marker, value)| stamped.gsub(marker, value) }
    end

    private

    def replacements
      piece = fragment
      {
        ClearLink::HTML_MARKER => piece&.html.to_s,
        ClearLink::TEXT_MARKER => piece&.text.to_s,
        ClearLink::URL_MARKER => piece&.url.to_s,
        ClearLink::DEADLINE_MARKER => piece&.deadline_text.to_s
      }
    end

    def fragment
      return preview_fragment if @preview

      notice = notice_for_mail
      user = @queued_mail.recipient
      return if notice.nil? || !user.is_a?(User)
      return unless ClearLink::CLEAR_LINK_MAILER_ACTIONS.include?(@queued_mail.mailer_action.to_s)

      ClearLink.for(notice: notice, user: user, action: @queued_mail.mailer_action, now: @now)
    end

    def notice_for_mail
      args = @queued_mail.mailer_args || {}
      notice_id = args['parking_notice_id'] || args[:parking_notice_id]
      ParkingNotice.find_by(id: notice_id) if notice_id.present?
    end

    def preview_fragment
      url = ClearLink.preview_url
      ClearLink::Fragment.new(
        url: url, expires_at: nil, deadline_text: ClearLink::PREVIEW_DEADLINE, label: 'Clear this permit',
        html: preview_html(url), text: preview_text(url)
      )
    end

    def preview_html(url)
      "<p>#{ClearLink.button(url: url, label: 'Clear this permit')}</p>\n" \
        "<p><strong>This button works until #{ClearLink::PREVIEW_DEADLINE}.</strong> " \
        'It opens a page where you confirm. It does not sign you in.</p>'
    end

    def preview_text(url)
      "Clear this permit: #{url}\nThis button works until #{ClearLink::PREVIEW_DEADLINE}. " \
        'It opens a page where you confirm. It does not sign you in.'
    end
  end
end
