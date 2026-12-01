module TextFragments
  # Editable copy for training topics.
  module TrainingSeeds
    ENFORCED_TOOLTIP_KEY = 'training_topic_enforced_tooltip'.freeze
    ENFORCED_TOOLTIP_DEFAULT = 'Training requirement is enforced in software: using this requires ' \
                               'signing in as someone trained in this topic.'.freeze

    module_function

    def seed!
      TextFragment.ensure_exists!(
        key: ENFORCED_TOOLTIP_KEY,
        title: 'Training: Enforced topic explanation',
        content: ENFORCED_TOOLTIP_DEFAULT
      )
    end

    # Plain text, since it is shown as a tooltip. Falls back to the default when the fragment is
    # missing or blank.
    def enforced_tooltip
      content = TextFragment.content_for(ENFORCED_TOOLTIP_KEY).to_s
      text = ActionController::Base.helpers.strip_tags(content).squish
      text.presence || ENFORCED_TOOLTIP_DEFAULT
    end
  end
end
