class AddCancellationLinkSequenceToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :cancellation_link_sequence, :integer, null: false, default: 0
  end
end
