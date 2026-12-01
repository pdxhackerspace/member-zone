# Seeds the editable explanation shown on a training topic's "Enforced" badge.
class SeedTrainingTopicEnforcedTooltip < ActiveRecord::Migration[8.1]
  def up
    TextFragments::TrainingSeeds.seed!
  end

  def down
    TextFragment.where(key: TextFragments::TrainingSeeds::ENFORCED_TOOLTIP_KEY).delete_all
  end
end
