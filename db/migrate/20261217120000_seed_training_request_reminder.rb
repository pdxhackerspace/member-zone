class SeedTrainingRequestReminder < ActiveRecord::Migration[8.1]
  def up
    EmailTemplate.seed_defaults!
    ReminderSetting.seed_defaults!
  end

  def down
    EmailTemplate.where(key: 'training_request_reminder').delete_all
    ReminderSetting.where(key: 'training_request').delete_all
  end
end
