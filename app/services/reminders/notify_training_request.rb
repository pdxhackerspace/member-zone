module Reminders
  # Reminds the trainers of a topic that a request is still open. Disabled until an admin
  # turns it on. The request email already told them; this is the follow-up.
  #
  # One sequence per request. Mail held for review does not move the clock — the queue
  # records the send when the message actually leaves, and a request that already has an
  # unsent reminder is left alone so the next morning does not queue another.
  class NotifyTrainingRequest
    def self.call(now: Time.current)
      new(now: now).call
    end

    def initialize(now:)
      @now = now
    end

    def call
      return unless TrainingRequestEligibility.reminder_enabled?

      TrainingRequestEligibility.due(now: @now).find_each { |request| notify(request) }
    end

    private

    def notify(request)
      request.with_lock do
        return unless TrainingRequestEligibility.due?(request, now: @now)

        results = deliver_to_trainers(request)
        record(request, results)
      end
    rescue StandardError => e
      Rails.logger.error("[NotifyTrainingRequest] training_request_id=#{request.id} #{e.class}: #{e.message}")
    end

    def deliver_to_trainers(request)
      trainers_for(request).filter_map { |trainer| deliver(request, trainer) }
    end

    def trainers_for(request)
      request.training_topic.trainers.merge(User.active).order(:full_name, :id)
             .select { |trainer| trainer.email.present? && !TrainingRequestEligibility.opted_out?(trainer) }
    end

    def deliver(request, trainer)
      QueuedMail.enqueue(:training_request_reminder, trainer, **TrainingRequestMessage.for(request, now: @now))
    rescue StandardError => e
      Rails.logger.error(
        "[NotifyTrainingRequest] training_request_id=#{request.id} trainer_id=#{trainer.id} " \
        "#{e.class}: #{e.message}"
      )
      nil
    end

    def record(request, results)
      return unless results.any?(QueuedMail::ImmediateDelivery)

      # Stamp after the copies exist. A retry queued during this run is created after the
      # job's start time, and using that earlier time would make the retry look like a new cycle.
      TrainingRequestEligibility.record_delivery!(request, at: Time.current)
    end
  end
end
