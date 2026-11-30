class TrainingAgreementSection < ApplicationRecord
  belongs_to :training_agreement
  has_many :items, -> { order(:position, :id) }, class_name: 'TrainingAgreementItem',
                                                 foreign_key: :training_agreement_section_id,
                                                 dependent: :destroy, inverse_of: :section

  accepts_nested_attributes_for :items, allow_destroy: true

  validates :name, length: { maximum: 120 }
  validates :position, numericality: { only_integer: true, greater_than_or_equal_to: 0 }

  def ordered_items
    items.reject(&:marked_for_destruction?).sort_by { |item| [item.position.to_i, item.id.to_i] }
  end
end
