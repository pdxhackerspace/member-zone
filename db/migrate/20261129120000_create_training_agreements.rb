class CreateTrainingAgreements < ActiveRecord::Migration[8.1]
  def change
    create_table :training_agreements do |t|
      t.references :training_topic, null: false, foreign_key: true, index: { unique: true }
      t.string :status, null: false, default: 'draft'
      t.boolean :required, null: false, default: false
      t.integer :grace_period_days, null: false, default: 30
      t.boolean :trainers_can_edit, null: false, default: false
      t.datetime :published_at
      t.timestamps
    end

    create_table :training_agreement_sections do |t|
      t.references :training_agreement, null: false, foreign_key: true
      t.string :name
      t.integer :position, null: false, default: 0
      t.boolean :trainers_only, null: false, default: false
      t.timestamps
    end

    create_table :training_agreement_items do |t|
      t.references :training_agreement_section, null: false, foreign_key: true,
                                                index: { name: 'index_agreement_items_on_section_id' }
      t.text :body_html, null: false
      t.integer :position, null: false, default: 0
      t.boolean :trainers_only, null: false, default: false
      t.timestamps
    end

    create_table :training_agreement_acknowledgements do |t|
      t.references :training_agreement_item, null: false, foreign_key: true, index: false
      t.references :user, null: false, foreign_key: true
      t.timestamps
      t.index %i[training_agreement_item_id user_id],
              unique: true,
              name: 'index_agreement_acks_on_item_and_user'
    end

    add_column :membership_settings, :training_agreement_enforcement_enabled, :boolean, null: false, default: false
    add_column :membership_settings, :training_agreement_enforcement_enabled_at, :datetime
  end
end
