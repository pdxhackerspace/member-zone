class SeedAddOnChangeTemplates < ActiveRecord::Migration[8.1]
  KEYS = %w[add_on_added add_on_changed add_on_removed].freeze

  def up
    EmailTemplate.seed_defaults!
  end

  def down
    EmailTemplate.where(key: KEYS).delete_all
  end
end
