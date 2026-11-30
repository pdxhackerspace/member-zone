# Whether the organization actually requires this training before members use what it covers.
# Member Zone does not act on it; it is there to tell members. The migration also seeds the
# email template sent when the flag changes; fresh databases get it from db:seed.
class AddEnforcedToTrainingTopics < ActiveRecord::Migration[8.1]
  def up
    add_column :training_topics, :enforced, :boolean, null: false, default: false
    EmailTemplate.seed_defaults!
  end

  def down
    EmailTemplate.where(key: 'training_topic_enforcement_changed').delete_all
    remove_column :training_topics, :enforced
  end
end
