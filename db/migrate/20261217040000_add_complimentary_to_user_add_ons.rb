class AddComplimentaryToUserAddOns < ActiveRecord::Migration[8.1]
  def change
    add_column :user_add_ons, :complimentary, :boolean, null: false, default: false
  end
end
