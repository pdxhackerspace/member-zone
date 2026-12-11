class ParkingNoticeMember < ApplicationRecord
  # How long a clear link in an arrival reminder keeps working. Opening the link does not
  # clear the notice; the page it opens does, so a mail scanner following the URL is harmless.
  ARRIVAL_CLEARANCE_TTL = 7.days

  # Issued emails and the four reminders. Minted when the message is sent, not when it is
  # queued, so time spent waiting for review does not use up the window. Notice state is
  # deliberately left out of the block: clearing is idempotent, and a second press should
  # say so rather than look like a dead link.
  EMAIL_CLEARANCE_TTL = 24.hours

  belongs_to :parking_notice
  belongs_to :user

  validates :user_id, uniqueness: { scope: :parking_notice_id }

  generates_token_for :arrival_clearance, expires_in: ARRIVAL_CLEARANCE_TTL do
    "#{parking_notice_id}:#{user_id}"
  end

  generates_token_for :email_clearance, expires_in: EMAIL_CLEARANCE_TTL do
    "#{parking_notice_id}:#{user_id}"
  end
end
