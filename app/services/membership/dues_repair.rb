module Membership
  # Corrects dues dates that were saved from the wrong plan, and puts back members who
  # are still paid up but were expired off that wrong date. Preview first.
  #
  # Banned, deceased, cancelled, and guest members are skipped. A guest's date is an
  # access window someone chose. So is a cancellation that has already expired into
  # inactive_member: the notice is still on file, and restoring them would undo it.
  # Sponsored members with a past date are listed and left as they are: that date may
  # be a leftover bill or a real end, and a person should decide which.
  class DuesRepair
    SKIP_STATES = %w[banned_member deceased_member cancelled_member guest_member].freeze
    RESTORABLE_STATES = %w[inactive_member overdue_member].freeze

    Result = Data.define(:user, :kind, :from_due, :to_due, :from_state, :to_state)

    def initialize(dry_run:)
      @dry_run = dry_run
      @results = []
      @skipped = Hash.new(0)
    end

    attr_reader :results, :skipped

    def call
      previous_skip = Current.skip_membership_state_email
      Current.skip_membership_state_email = true
      each_member { |user| consider(user) }
      self
    ensure
      Current.skip_membership_state_email = previous_skip
    end

    def reviews
      results.select { |result| result.kind == :review }
    end

    def changes
      results.reject { |result| result.kind == :review }
    end

    private

    def each_member(&)
      User.non_service_accounts.includes(
        :membership_plan, :paypal_payments, :recharge_payments, cash_payments: :membership_plan
      ).find_each(&)
    end

    def consider(user)
      return record_review(user) if user.sponsored_member?
      return if skip?(user)
      return if skip_cancellation?(user)

      coverage = PaymentCoverage.new(user)
      return if coverage.latest_paid_on.blank?

      proposal = proposal_for(user, coverage)
      return if proposal.nil?

      @results << proposal
      apply!(user, coverage, proposal) unless @dry_run
    end

    def skip?(user)
      return false unless user.membership_state.in?(SKIP_STATES)

      @skipped[user.membership_state] += 1
      true
    end

    # cancelled_member expires to inactive_member, and the cancellation column stays.
    # Restoring from the corrected date would clear that and give access back.
    def skip_cancellation?(user)
      return false unless user.cancellation_on_file?

      @skipped['cancelled_member'] += 1
      true
    end

    def record_review(user)
      return if user.dues_due_at.blank? || user.dues_due_at.to_date >= Date.current

      @results << Result.new(user: user, kind: :review, from_due: user.dues_due_at, to_due: user.dues_due_at,
                             from_state: user.membership_state, to_state: user.membership_state)
    end

    def proposal_for(user, coverage)
      from_due = user.dues_due_at
      target_due = coverage.dues_due_at
      date_changes = target_due.present? && target_due.to_date != from_due&.to_date
      user.dues_due_at = target_due if date_changes
      restore = restorable?(user)
      return nil unless date_changes || restore

      repair_result(user, from_due, target_due, date_changes, restore)
    ensure
      user.dues_due_at = from_due
    end

    def repair_result(user, from_due, target_due, date_changes, restore)
      Result.new(
        user: user, kind: restore ? :restored : :corrected, from_due: from_due,
        to_due: date_changes ? target_due : from_due, from_state: user.membership_state,
        to_state: restore ? 'current_member' : user.effective_membership_state
      )
    end

    def restorable?(user)
      return false unless user.membership_state.in?(RESTORABLE_STATES)

      ends_at = user.dues_grace_ends_at
      ends_at.present? && ends_at > Time.current
    end

    def apply!(user, coverage, proposal)
      user.dues_due_at = proposal.to_due
      sync_last_payment!(user, coverage)
      return restore!(user) if proposal.kind == :restored

      user.save! if user.changed?
      MembershipStateResolution::MAX_EXPIRY_HOPS.times { break unless user.expire_membership_state! }
    end

    def restore!(user)
      user.membership_ended_date = nil
      user.transition_to!('current_member')
    end

    def sync_last_payment!(user, coverage)
      paid_on = coverage.latest_paid_on
      return if paid_on.blank? || (user.last_payment_date.present? && user.last_payment_date >= paid_on)

      user.last_payment_date = paid_on
    end
  end
end
