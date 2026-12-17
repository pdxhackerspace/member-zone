module Reminders
  # Open training requests that still have a trainer who can be emailed.
  #
  # The subject of the sequence is the request, not the trainer: every trainer of the topic
  # hears about the same request, and one send moves the clock for all of them. The cadence
  # counts from the day the member asked, so the start offset is how long a request may sit
  # before anyone is chased about it. Recording the training or dismissing the request is
  # what ends the sequence.
  class TrainingRequestEligibility
    extend Cadence

    REMINDER_KEY = 'training_request'.freeze
    ANCHOR_SQL = 'training_requests.created_at'.freeze
    MAILER_ACTION = 'training_request_reminder'.freeze

    WITH_ACTIVE_TRAINER_SQL = <<~SQL.squish
      EXISTS (
        SELECT 1
        FROM trainer_capabilities
        INNER JOIN users trainers ON trainers.id = trainer_capabilities.user_id
        WHERE trainer_capabilities.training_topic_id = training_requests.training_topic_id
          AND trainers.active = TRUE
          AND trainers.email IS NOT NULL
          AND trainers.email ~ '\\S'
      )
    SQL

    WITHOUT_PENDING_REMINDER_MAIL_SQL = <<~SQL.squish
      NOT EXISTS (
        SELECT 1
        FROM queued_mails
        WHERE queued_mails.mailer_action = '#{MAILER_ACTION}'
          AND queued_mails.status IN ('pending', 'approved')
          AND queued_mails.sent_at IS NULL
          AND queued_mails.mailer_args ->> 'training_request_id' = training_requests.id::text
      )
    SQL

    def self.reminder_key
      REMINDER_KEY
    end

    def self.anchor(request)
      request.created_at
    end

    def self.due(now: Time.current)
      ids = []
      candidates(now: now).find_each { |request| ids << request.id if due?(request, now: now) }
      TrainingRequest.where(id: ids).includes(:user, :training_topic).order(:created_at)
    end

    def self.count_due(now: Time.current)
      due(now: now).count
    end

    def self.total_awaiting
      outstanding.count
    end

    def self.due?(request, now: Time.current)
      return false unless request.pending?
      return false unless active_trainer?(request)
      return false if pending_reminder_mail?(request)

      cadence_due?(request, now: now)
    end

    def self.candidates(now: Time.current)
      DeliveryScope.candidates(outstanding.where(WITHOUT_PENDING_REMINDER_MAIL_SQL),
                               key: REMINDER_KEY, anchor_sql: ANCHOR_SQL, now: now)
                   .order(:created_at)
    end

    def self.outstanding
      TrainingRequest.pending.where(WITH_ACTIVE_TRAINER_SQL)
    end

    def self.pending_reminder_mail?(request)
      QueuedMail.where(status: %w[pending approved], sent_at: nil, mailer_action: MAILER_ACTION)
                .exists?(["mailer_args ->> 'training_request_id' = ?", request.id.to_s])
    end

    def self.active_trainer?(request)
      request.training_topic.trainers.merge(User.active).any? { |trainer| trainer.email.present? }
    end

    private_class_method :outstanding, :active_trainer?
  end
end
