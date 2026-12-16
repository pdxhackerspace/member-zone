class SeedAddOnPaymentTemplates < ActiveRecord::Migration[8.1]
  KEYS = %w[add_on_payment_needed add_on_payment_lapsed].freeze

  def up
    EmailTemplate.seed_defaults!
    ReminderSetting.seed_defaults!
  end

  def down
    EmailTemplate.where(key: KEYS).delete_all
    ReminderSetting.where(key: 'add_on_unpaid').delete_all
  end
end
