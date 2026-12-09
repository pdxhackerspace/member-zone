class AddCostModeAndCaseInsensitiveLabels < ActiveRecord::Migration[8.1]
  def up
    add_column :add_ons, :cost_mode, :string, null: false, default: 'tbd'

    remove_index :add_on_units, name: 'index_add_on_units_on_add_on_id_and_label'
    add_index :add_on_units, 'add_on_id, lower(label)',
              unique: true,
              name: 'index_add_on_units_on_lower_label'

    remove_index :user_add_ons, name: 'index_user_add_ons_on_identifier_while_held'
    add_index :user_add_ons, 'add_on_id, lower(identifier)',
              unique: true,
              where: "status IN ('pending', 'active') AND identifier IS NOT NULL",
              name: 'index_user_add_ons_on_identifier_while_held'
  end

  def down
    remove_index :user_add_ons, name: 'index_user_add_ons_on_identifier_while_held'
    add_index :user_add_ons, %i[add_on_id identifier],
              unique: true,
              where: "status IN ('pending', 'active') AND identifier IS NOT NULL",
              name: 'index_user_add_ons_on_identifier_while_held'

    remove_index :add_on_units, name: 'index_add_on_units_on_lower_label'
    add_index :add_on_units, %i[add_on_id label],
              unique: true,
              name: 'index_add_on_units_on_add_on_id_and_label'

    remove_column :add_ons, :cost_mode
  end
end
