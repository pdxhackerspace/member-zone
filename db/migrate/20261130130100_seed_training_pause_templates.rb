# Adds the training paused/resumed email templates to databases that already exist.
# Fresh databases get them from db:seed.
class SeedTrainingPauseTemplates < ActiveRecord::Migration[8.1]
  TEMPLATE_KEYS = %w[training_paused training_resumed].freeze

  def up
    EmailTemplate.seed_defaults!
  end

  def down
    EmailTemplate.where(key: TEMPLATE_KEYS).destroy_all
  end
end
