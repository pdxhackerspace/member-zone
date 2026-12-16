class TrackRechargeSubscriptions < ActiveRecord::Migration[8.1]
  def change
    create_table :recharge_products do |t|
      t.string :external_product_id, null: false, default: ''
      t.string :external_variant_id, null: false, default: ''
      t.string :product_title
      t.string :variant_title
      t.string :sku
      t.decimal :last_seen_price, precision: 12, scale: 2
      t.boolean :includes_membership, null: false, default: false
      t.boolean :ignored, null: false, default: false
      t.datetime :reviewed_at
      t.timestamps
    end
    add_index :recharge_products, %i[external_product_id external_variant_id],
              unique: true, name: 'index_recharge_products_on_external_ids'

    create_table :recharge_subscriptions do |t|
      t.string :recharge_id, null: false
      t.references :user, foreign_key: true
      t.references :recharge_product, foreign_key: true
      t.string :customer_id
      t.string :status
      t.string :product_title
      t.string :variant_title
      t.string :sku
      t.string :external_product_id
      t.string :external_variant_id
      t.decimal :price, precision: 12, scale: 2
      t.integer :quantity, null: false, default: 1
      t.datetime :next_charge_at
      t.datetime :cancelled_at
      t.datetime :last_synced_at
      t.jsonb :raw_attributes, null: false, default: {}
      t.timestamps
    end
    add_index :recharge_subscriptions, :recharge_id, unique: true
    add_index :recharge_subscriptions, :customer_id
    add_index :recharge_subscriptions, :status
    add_index :recharge_subscriptions, %i[external_product_id external_variant_id],
              name: 'index_recharge_subscriptions_on_external_ids'
    add_index :recharge_subscriptions, :raw_attributes, using: :gin

    create_table :recharge_product_entitlements do |t|
      t.references :recharge_product, null: false, foreign_key: true
      t.references :add_on_plan, null: false, foreign_key: true
      t.integer :quantity, null: false, default: 1
      t.timestamps
    end
    add_index :recharge_product_entitlements, %i[recharge_product_id add_on_plan_id],
              unique: true, name: 'index_recharge_product_entitlements_on_product_and_plan'

    add_column :user_add_ons, :payment_status, :string, null: false, default: 'not_tracked'
    add_column :user_add_ons, :payment_status_changed_at, :datetime
    add_reference :user_add_ons, :recharge_subscription, foreign_key: { on_delete: :nullify }
    add_index :user_add_ons, :payment_status

    add_column :users, :unclaimed_add_on_payments_count, :integer, null: false, default: 0
    add_index :users, :unclaimed_add_on_payments_count

    add_column :membership_settings, :add_on_payment_grace_days, :integer, null: false, default: 7
  end
end
