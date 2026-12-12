# Values the add-on emails substitute. Names, labels and prices only.
module AddOnMailVariables
  KEYS = %i[
    add_on_name add_on_identifier add_on_member_name add_on_cost add_ons_url
    add_on_changes add_on_changes_html add_on_payment_link user_add_on_id
  ].freeze

  module_function

  def from(user_add_on, staff:)
    {
      add_on_name: user_add_on.add_on.name,
      add_on_identifier: user_add_on.display_identifier.to_s,
      add_on_member_name: user_add_on.user.display_name,
      add_on_cost: user_add_on.cost_label,
      add_ons_url: staff ? staff_url : member_url(user_add_on),
      add_on_payment_link: user_add_on.membership_plan&.payment_link.to_s,
      user_add_on_id: user_add_on.id
    }
  end

  def call(opts)
    opts = opts.to_h.symbolize_keys
    KEYS.index_with { |key| opts[key].to_s }
  end

  def applicable?(extra_args)
    extra_args.to_h.symbolize_keys.keys.intersect?(KEYS)
  end

  def staff_url
    absolute { |helpers, options| helpers.user_add_ons_url(**options) } || fallback('/user_add_ons')
  end

  def member_url(user_add_on)
    absolute { |helpers, options| helpers.member_add_on_url(user_add_on, **options) } ||
      fallback("/member_add_ons/#{user_add_on.id}")
  end

  def absolute
    helpers = Rails.application.routes.url_helpers
    options = Rails.application.config.action_mailer.default_url_options || {}
    yield helpers, options
  rescue ArgumentError, ActionController::UrlGenerationError
    nil
  end

  def fallback(path)
    "#{ENV.fetch('APP_BASE_URL', 'http://localhost:3000').chomp('/')}#{path}"
  end
end
