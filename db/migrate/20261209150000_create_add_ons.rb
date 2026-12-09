class CreateAddOns < ActiveRecord::Migration[8.1]
  def change
    create_table :add_ons do |t|
      t.string :name, null: false
      t.text :description
      t.string :category, null: false
      t.string :approval_mode, null: false, default: 'immediate'
      t.string :identifier_mode, null: false, default: 'none'
      t.string :identifier_label
      t.string :identifier_example
      t.boolean :visible, null: false, default: true
      t.integer :display_order, null: false, default: 1
      t.timestamps
    end
    add_index :add_ons, :name, unique: true
    add_index :add_ons, :category
    add_index :add_ons, :visible
    add_index :add_ons, :display_order

    create_table :add_on_plans do |t|
      t.references :add_on, null: false, foreign_key: true
      t.references :membership_plan, null: false, foreign_key: true
      t.timestamps
    end
    add_index :add_on_plans, %i[add_on_id membership_plan_id], unique: true

    create_table :add_on_units do |t|
      t.references :add_on, null: false, foreign_key: true
      t.string :label, null: false
      t.boolean :active, null: false, default: true
      t.timestamps
    end
    add_index :add_on_units, %i[add_on_id label], unique: true
    add_index :add_on_units, :active

    create_table :user_add_ons do |t|
      t.references :user, null: false, foreign_key: true
      t.references :add_on, null: false, foreign_key: true
      t.references :membership_plan, foreign_key: true
      t.references :add_on_unit, foreign_key: true
      t.string :identifier
      t.string :status, null: false, default: 'pending'
      t.date :started_on
      t.date :ended_on
      t.references :approved_by, foreign_key: { to_table: :users }
      t.text :notes
      t.timestamps
    end
    add_index :user_add_ons, :status
    add_index :user_add_ons, :started_on
    add_index :user_add_ons, :add_on_unit_id,
              unique: true,
              where: "status IN ('pending', 'active') AND add_on_unit_id IS NOT NULL",
              name: 'index_user_add_ons_on_unit_while_held'
    add_index :user_add_ons, %i[add_on_id identifier],
              unique: true,
              where: "status IN ('pending', 'active') AND identifier IS NOT NULL",
              name: 'index_user_add_ons_on_identifier_while_held'
  end
end
