class AddOnUnit < ApplicationRecord
  belongs_to :add_on
  has_many :user_add_ons, dependent: :restrict_with_error

  validates :label, presence: true, uniqueness: { scope: :add_on_id, case_sensitive: false }

  scope :active, -> { where(active: true) }
  scope :ordered, lambda {
    order(Arel.sql("CASE WHEN label ~ '^[0-9]+$' THEN LPAD(label, 8, '0') ELSE label END"))
  }

  def occupied?
    user_add_ons.holding.exists?
  end
end
