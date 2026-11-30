module TrainingTopics
  # Emails members that a training topic became enforced, or stopped being enforced.
  #
  # The editor picks the audience when they flip the flag: the members already trained in the
  # topic, or every active member, since a change in enforcement matters most to people who are
  # not trained yet. Each email goes through QueuedMail, so opt-outs, recipient guards and the
  # review queue apply exactly as they do to any other member email.
  class EnforcementNotice
    AUDIENCES = %w[trained members].freeze
    MAILER_ACTION = :training_topic_enforcement_changed

    def self.call(...)
      new(...).call
    end

    def initialize(topic:, enforced:, audience:)
      @topic = topic
      @enforced = enforced
      @audience = audience.to_s
    end

    # Returns how many emails were queued. Sends nothing if the flag has moved again since the
    # editor asked, so a quick change of mind does not tell members the opposite of the truth.
    def call
      return 0 unless AUDIENCES.include?(@audience)
      return 0 unless @topic.enforced? == @enforced

      recipients.find_each.count { |user| QueuedMail.enqueue(MAILER_ACTION, user, **mail_args).present? }
    end

    def recipients
      scope = User.active.non_service_accounts
      return scope unless @audience == 'trained'

      scope.where(id: Training.where(training_topic_id: @topic.id).select(:trainee_id))
    end

    private

    def mail_args
      {
        reason: "#{@topic.name} #{@enforced ? 'is now enforced' : 'is no longer enforced'}",
        training_topic: @topic.name,
        enforced: @enforced,
        training_topic_url: training_topic_url
      }
    end

    def training_topic_url
      url_options = Rails.application.config.action_mailer.default_url_options || {}
      Rails.application.routes.url_helpers.training_catalog_topic_url(@topic, **url_options)
    rescue ArgumentError, ActionController::UrlGenerationError
      "#{ENV.fetch('APP_BASE_URL', 'http://localhost:3000').chomp('/')}/training/#{@topic.id}"
    end
  end
end
