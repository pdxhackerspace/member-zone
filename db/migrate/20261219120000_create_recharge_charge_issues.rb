class CreateRechargeChargeIssues < ActiveRecord::Migration[8.1]
  def change
    create_table :recharge_charge_issues do |t|
      t.string :recharge_id, null: false
      t.references :user, foreign_key: true
      t.string :customer_id
      t.string :status
      t.string :error_type
      t.text :error_message
      t.integer :attempts, null: false, default: 0
      t.datetime :scheduled_at
      t.datetime :next_retry_at
      t.datetime :last_attempt_at
      t.datetime :resolved_at
      t.jsonb :raw_attributes, null: false, default: {}
      t.datetime :last_synced_at
      t.timestamps
    end

    add_index :recharge_charge_issues, :recharge_id, unique: true
    add_index :recharge_charge_issues, :customer_id
    add_index :recharge_charge_issues, :resolved_at
    add_index :recharge_charge_issues, :next_retry_at
  end
end
