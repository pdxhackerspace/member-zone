class SeedAddOns < ActiveRecord::Migration[8.1]
  ADD_ONS = [
    ['Locker', 'Locker', 'Locker number', 'B-12'],
    ['Storage bin', 'Storage bin', 'Bin number', '14']
  ].freeze

  def up
    Privilege.seed_defaults!
    EmailTemplate.seed_defaults!
    ADD_ONS.each do |name, category, label, example|
      next if AddOn.exists?(name: name)

      AddOn.create!(
        name: name,
        category: category,
        approval_mode: 'immediate',
        identifier_mode: 'free_text',
        identifier_label: label,
        identifier_example: example,
        visible: true,
        display_order: 1
      )
    end
  end

  def down
    EmailTemplate.where(key: %w[add_on_requested add_on_approved add_on_declined]).delete_all
    Privilege.where(key: %w[add_ons.manage add_ons.assign]).destroy_all
    AddOn.where(name: ADD_ONS.map(&:first)).find_each do |add_on|
      add_on.destroy if add_on.user_add_ons.none?
    end
  end
end
