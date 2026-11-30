# Template variables for the email sent when a training topic becomes enforced or stops being
# enforced. Built from the plain values the mail is queued with (topic name, the new state, a
# link) so a queued message can be regenerated later.
module TrainingEnforcementMailVariables
  KEYS = %i[enforced training_topic_url].freeze

  ENFORCED_DETAILS = 'From now on you need to be trained in it before you use it. ' \
                     'If you are not trained yet, you can request training from the topic page.'.freeze
  NOT_ENFORCED_DETAILS = 'Training is still offered and recommended, but it is no longer required ' \
                         'before you use it.'.freeze

  module_function

  def applicable?(extra_args)
    KEYS.any? { |key| extra_args.key?(key) }
  end

  # What a queued message keeps so the mailer can rebuild it.
  def mailer_args(extra_args)
    extra_args.slice(:training_topic, *KEYS)
  end

  def call(extra_args)
    enforced = ActiveModel::Type::Boolean.new.cast(extra_args[:enforced]) || false
    vars = {
      enforcement_status: enforced ? 'now enforced' : 'no longer enforced',
      enforcement_details: enforced ? ENFORCED_DETAILS : NOT_ENFORCED_DETAILS,
      training_topic_url: extra_args[:training_topic_url].to_s
    }
    vars[:training_topic] = extra_args[:training_topic].to_s if extra_args.key?(:training_topic)
    vars
  end
end
