module Membership
  # Membership dates payments:link writes from a member's payment history.
  # Cash counts. A due date moves later when coverage says so, and never earlier —
  # shortening a date someone already has is the repair task's job, after a preview.
  class LinkedPaymentDates
    EXCLUDED_DUE_STATES = %w[guest_member sponsored_member].freeze

    def initialize(user)
      @user = user
    end

    def updates
      return {} if payment_times.empty?

      changes = {}
      assign_start_date(changes)
      assign_ended_date(changes)
      assign_dues_due_at(changes)
      changes
    end

    private

    def payment_times
      @payment_times ||= paypal_times + recharge_times + cash_times
    end

    def paypal_times
      @user.paypal_payments.where.not(transaction_time: nil).order(:transaction_time).pluck(:transaction_time)
    end

    def recharge_times
      @user.recharge_payments.where.not(processed_at: nil).order(:processed_at).pluck(:processed_at)
    end

    def cash_times
      @user.cash_payments.where.not(paid_on: nil).order(:paid_on).pluck(:paid_on).map(&:in_time_zone)
    end

    def earliest
      payment_times.min
    end

    def latest
      payment_times.max
    end

    def assign_start_date(changes)
      return if earliest.blank? || @user.membership_start_date.present?

      changes[:membership_start_date] = (earliest + 1.month).to_date
    end

    def assign_ended_date(changes)
      return if latest.blank?
      return clear_ended_date(changes) if covered_through_today?

      window = @user.payment_currency_window
      if window && latest.to_date < window.ago.to_date
        changes[:membership_ended_date] = (latest + 1.month).to_date
      elsif @user.membership_ended_date.present?
        changes[:membership_ended_date] = nil
      end
    end

    def covered_through_today?
      covered_until = PaymentCoverage.new(@user).dues_due_at
      covered_until.present? && covered_until > Time.current
    end

    def clear_ended_date(changes)
      changes[:membership_ended_date] = nil if @user.membership_ended_date.present?
    end

    def assign_dues_due_at(changes)
      return if @user.membership_state.in?(EXCLUDED_DUE_STATES)

      at = PaymentCoverage.new(@user).dues_due_at
      return if at.blank?
      return if @user.dues_due_at.present? && at.to_date <= @user.dues_due_at.to_date

      changes[:dues_due_at] = at
    end
  end
end
