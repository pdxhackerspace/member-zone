class CreateAddOnComplimentaryGroups < ActiveRecord::Migration[8.1]
  def change
    create_table :add_on_complimentary_groups do |t|
      t.references :add_on, null: false, foreign_key: true
      t.references :application_group, null: false, foreign_key: true
      t.timestamps
    end

    add_index :add_on_complimentary_groups, %i[add_on_id application_group_id],
              unique: true, name: 'index_add_on_complimentary_groups_on_add_on_and_group'
  end
end
