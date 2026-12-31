class RechargeChargeIssue < ApplicationRecord
  include SensitiveFields

  encrypts_sensitive_json :raw_attributes

  belongs_to :user, optional: true

  validates :recharge_id, presence: true, uniqueness: true
  validates :attempts, numericality: { only_integer: true, greater_than_or_equal_to: 0 }

  scope :unresolved, -> { where(resolved_at: nil) }
  scope :unmatched, -> { unresolved.where(user_id: nil) }
  scope :failing, -> { unresolved.where(status: 'ERROR') }
  scope :max_retries, -> { failing.where(error_type: 'CLOSED_MAX_RETRIES_REACHED') }
  scope :retrying, -> { failing.where.not(next_retry_at: nil).where.not(error_type: 'CLOSED_MAX_RETRIES_REACHED') }

  def resolved?
    resolved_at.present?
  end

  def max_retries?
    error_type == 'CLOSED_MAX_RETRIES_REACHED'
  end
end
