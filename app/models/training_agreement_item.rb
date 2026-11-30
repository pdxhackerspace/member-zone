class TrainingAgreementItem < ApplicationRecord
  belongs_to :section, class_name: 'TrainingAgreementSection', foreign_key: :training_agreement_section_id,
                       inverse_of: :items
  has_many :acknowledgements, class_name: 'TrainingAgreementAcknowledgement', dependent: :destroy,
                              inverse_of: :item

  validates :position, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validate :body_has_text

  after_update :clear_acknowledgements_when_wording_changes

  def for_trainers_only?
    trainers_only? || section.trainers_only?
  end

  def body_html=(value)
    super(TrainingAgreements::Html.sanitize(value))
  end

  private

  def body_has_text
    return if TrainingAgreements::Html.text(body_html).present?

    errors.add(:body_html, "can't be blank")
  end

  def clear_acknowledgements_when_wording_changes
    return unless saved_change_to_body_html?

    acknowledgements.destroy_all
  end
end
