module Reminders
  # The variables one training-request reminder carries. Built once per request and sent to
  # each of its trainers, so they all describe the same wait.
  class TrainingRequestMessage
    def self.for(request, now:)
      new(request, now).to_h
    end

    def initialize(request, now)
      @request = request
      @now = now
    end

    def to_h
      {
        training_topic: topic.name,
        requester_name: requester.display_name,
        trainer_names: trainer_names,
        contact_details: contact_lines.join('<br>'),
        contact_details_text: contact_lines.join("\n"),
        request_age_days: age_days.to_s,
        training_request_url: training_request_url,
        training_request_id: @request.id,
        reason: "Training request still waiting for #{topic.name}",
        **contact
      }
    end

    private

    def topic
      @request.training_topic
    end

    def requester
      @request.user
    end

    def contact
      @contact ||= MemberMailer.training_request_contact_fields(
        user: requester,
        share_contact_info: @request.share_contact_info
      )
    end

    def contact_lines
      lines = ["Email: #{contact[:requester_email]}"]
      slack = contact[:requester_slack]
      lines << "Slack: #{slack}" if @request.share_contact_info && slack.present?
      lines
    end

    def trainer_names
      topic.trainers.merge(User.active).order(:full_name, :id).map(&:display_name).join(', ')
    end

    def age_days
      [(@now - @request.created_at) / 1.day, 0].max.floor
    end

    def training_request_url
      options = Rails.application.config.action_mailer.default_url_options || {}
      Rails.application.routes.url_helpers.edit_training_request_url(@request, **options)
    rescue ArgumentError, ActionController::UrlGenerationError
      "#{ENV.fetch('APP_BASE_URL', 'http://localhost:3000').chomp('/')}/training_requests/#{@request.id}/edit"
    end
  end
end
