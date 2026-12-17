module Membership
  # Wording for a member telling us they cancelled. The profile explanation is a text
  # fragment, so an admin can reword it. The reminder email is an email template; this
  # module is the copy seeded into that template and into databases that already have one.
  module CancellationNoticeCopy
    BUTTON_LABEL = "I've cancelled my membership".freeze
    BUTTON_STYLE = 'display: inline-block; padding: 12px 24px; background-color: #0d6efd; ' \
                   'color: #ffffff; text-decoration: none; border-radius: 6px; font-weight: bold'.freeze

    FRAGMENT_HTML = <<~HTML.squish.freeze
      <p>Already cancelled your payments? Let us know here. This marks your membership as
      cancelled in our records only — <strong>it does not cancel or change your payments</strong>.
      Those are managed separately with your payment provider, and you'll need to cancel them
      there. If a payment still comes through after this, your membership will be reactivated.</p>
    HTML

    EMAIL_INTRO_HTML = <<~HTML.squish.freeze
      <p><strong>Already cancelled?</strong> Shopify doesn't always notify us when a plan is
      cancelled. We apologize for the inconvenience, and we appreciate you letting us know.
      If you've cancelled, use the button below and we'll stop these reminders.</p>
    HTML

    EMAIL_OUTRO_HTML = <<~HTML.squish.freeze
      <p>This button only updates our records — it does not cancel your payments. If you
      haven't cancelled your plan yet, you'll need to do that separately.</p>
    HTML

    module_function

    def fragment_html
      FRAGMENT_HTML
    end

    def email_html(url: '{{cancel_membership_url}}')
      "#{EMAIL_INTRO_HTML}\n<p>#{button_html(url)}</p>\n#{EMAIL_OUTRO_HTML}\n"
    end

    def email_text(url: '{{cancel_membership_url}}')
      <<~TEXT
        Already cancelled? Shopify doesn't always notify us when a plan is cancelled.
        We apologize for the inconvenience, and we appreciate you letting us know.
        If you've cancelled, use the link below and we'll stop these reminders.

        #{BUTTON_LABEL}: #{url}

        This link only updates our records — it does not cancel your payments.
        If you haven't cancelled your plan yet, you'll need to do that separately.
      TEXT
    end

    # Appended once, so a reminder an admin already reworded keeps their copy and gains the
    # button. Skipped when the variable is already there, including templates seeded from
    # the default that has the paragraph in place.
    def append_to_payment_reminder!
      template = EmailTemplate.find_by(key: 'payment_past_due')
      return if template.nil? || template.body_html.include?('{{cancel_membership_url}}')

      template.update!(
        body_html: "#{template.body_html.rstrip}\n#{email_html}",
        body_text: "#{template.body_text.rstrip}\n#{email_text}"
      )
    end

    def url_for(user)
      return '' unless user.respond_to?(:generate_token_for)

      token = user.generate_token_for(:membership_cancellation)
      options = Rails.application.config.action_mailer.default_url_options || {}
      Rails.application.routes.url_helpers.membership_cancellation_url(token: token, **options)
    rescue ArgumentError, ActionController::UrlGenerationError
      base = ENV.fetch('APP_BASE_URL', 'http://localhost:3000').chomp('/')
      "#{base}/membership/cancel/#{user.generate_token_for(:membership_cancellation)}"
    end

    def button_html(url)
      %(<a href="#{ERB::Util.html_escape(url)}" style="#{BUTTON_STYLE}">#{BUTTON_LABEL}</a>)
    end
    private_class_method :button_html
  end
end
