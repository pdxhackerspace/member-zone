class AddWebhookHealthToPaymentProcessors < ActiveRecord::Migration[8.1]
  def change
    add_column :payment_processors, :webhook_health, :jsonb, null: false, default: {}
  end
end
