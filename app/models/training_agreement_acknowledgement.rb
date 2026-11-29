class TrainingAgreementAcknowledgement < ApplicationRecord
  belongs_to :item, class_name: 'TrainingAgreementItem', foreign_key: :training_agreement_item_id,
                    inverse_of: :acknowledgements
  belongs_to :user

  validates :user_id, uniqueness: { scope: :training_agreement_item_id }
end
