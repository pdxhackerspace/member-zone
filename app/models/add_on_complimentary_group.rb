class AddOnComplimentaryGroup < ApplicationRecord
  belongs_to :add_on
  belongs_to :application_group
end
