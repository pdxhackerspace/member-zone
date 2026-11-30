module TrainingAgreements
  # Item bodies are authored by trainers, not only admins, and will eventually be shown to
  # members. Stored HTML is the sanitized form; views run it through here again before rendering.
  class Html
    ALLOWED_TAGS = %w[p br strong em b i u s strike ul ol li a h1 h2 h3 h4 h5 h6 blockquote].freeze
    ALLOWED_ATTRIBUTES = %w[href target].freeze
    UNSAFE_TAGS = %w[script style iframe object embed].freeze

    def self.sanitize(html)
      return '' if html.blank?

      fragment = Loofah.fragment(html.to_s)
      fragment.css(UNSAFE_TAGS.join(',')).each(&:remove)
      cleaned = Rails::Html::SafeListSanitizer.new.sanitize(
        fragment.to_html,
        tags: ALLOWED_TAGS,
        attributes: ALLOWED_ATTRIBUTES
      ).to_s
      strip_unsafe_links(cleaned)
    end

    def self.text(html)
      Loofah.fragment(html.to_s).text.squish
    end

    def self.strip_unsafe_links(html)
      fragment = Loofah.fragment(html)
      fragment.css('a[href]').each do |anchor|
        href = anchor['href'].to_s
        anchor.remove_attribute('href') unless href.match?(%r{\Ahttps?://}i)
      end
      fragment.to_html.strip
    end
    private_class_method :strip_unsafe_links
  end
end
