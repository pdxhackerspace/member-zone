require 'test_helper'

class TrainingTopicsEnforcedTooltipTest < ActionView::TestCase
  include TrainingTopicsHelper

  setup do
    @topic = training_topics(:laser_cutting)
    @topic.update!(enforced: true)
  end

  test 'the badge falls back to the default explanation without a fragment' do
    TextFragment.where(key: TextFragments::TrainingSeeds::ENFORCED_TOOLTIP_KEY).delete_all

    assert_includes training_topic_enforced_badge(@topic),
                    %(title="#{TextFragments::TrainingSeeds::ENFORCED_TOOLTIP_DEFAULT}")
  end

  test 'the badge uses the text fragment as plain text' do
    TextFragment.where(key: TextFragments::TrainingSeeds::ENFORCED_TOOLTIP_KEY).delete_all
    TextFragment.create!(key: TextFragments::TrainingSeeds::ENFORCED_TOOLTIP_KEY, title: 'Enforced',
                         content: '<p>Badge in at the <strong>kiosk</strong> first.</p>')

    assert_includes training_topic_enforced_badge(@topic), 'title="Badge in at the kiosk first."'
  end

  test 'the seed creates the fragment with its default' do
    TextFragment.where(key: TextFragments::TrainingSeeds::ENFORCED_TOOLTIP_KEY).delete_all
    TextFragments::TrainingSeeds.seed!

    assert_equal TextFragments::TrainingSeeds::ENFORCED_TOOLTIP_DEFAULT,
                 TextFragment.content_for(TextFragments::TrainingSeeds::ENFORCED_TOOLTIP_KEY)
  end

  test 'topics that are not enforced get no badge' do
    @topic.update!(enforced: false)

    assert_nil training_topic_enforced_badge(@topic)
  end
end
