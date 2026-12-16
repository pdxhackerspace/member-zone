module Membership
  # How far a member's payments cover them. Recording a payment, deleting one, ending a
  # sponsorship, and the cleanup and link tasks all ask here, so they cannot disagree.
  #
  # Each payment contributes an end date. PayPal, Recharge, and Ko-fi use the member's
  # plan. A cash payment uses the plan on that payment. The due date is the latest of
  # those ends, so a smaller or backdated payment cannot shorten time already paid for.
  class PaymentCoverage
    def initialize(user, extra: nil, plan: nil)
      @user = user
      @extra = extra
      @plan = plan
    end

    def dues_due_at
      coverage_ends.max
    end

    def latest_paid_on
      contributions.filter_map { |contribution| contribution[:paid_on] }.max
    end

    # The plan on the cash payment that covers the member furthest, when that payment
    # is what the due date comes from. Paying members keep their own plan.
    def cash_plan
      winner = covering_contribution
      winner[:plan] if winner&.fetch(:cash)
    end

    private

    def covering_contribution
      dated = contributions.select { |contribution| coverage_end(contribution) }
      dated.max_by { |contribution| coverage_end(contribution) }
    end

    def coverage_ends
      contributions.filter_map { |contribution| coverage_end(contribution) }
    end

    def coverage_end(contribution)
      User.dues_due_at_from_payment_cycle(contribution[:paid_on], plan_for(contribution))
    end

    def plan_for(contribution)
      contribution[:plan] || @plan || @user.membership_plan
    end

    def contributions
      @contributions ||= paypal_contributions + recharge_contributions + kofi_contributions +
                         cash_contributions + extra_contributions
    end

    def paypal_contributions
      @user.paypal_payments.filter_map { |payment| dated(payment.transaction_time) }
    end

    def recharge_contributions
      @user.recharge_payments.filter_map { |payment| dated(payment.processed_at) }
    end

    def kofi_contributions
      return [] if @user.id.blank?

      KofiPayment.where(user_id: @user.id).where.not(timestamp: nil).pluck(:timestamp).filter_map { |time| dated(time) }
    end

    def cash_contributions
      @user.cash_payments.filter_map do |payment|
        next if payment.paid_on.blank?

        { paid_on: payment.paid_on.to_date, plan: payment.membership_plan, cash: true }
      end
    end

    def extra_contributions
      paid_on = @extra&.fetch(:paid_on, nil)
      return [] if paid_on.blank?

      [{ paid_on: paid_on.to_date, plan: @extra[:plan], cash: @extra[:plan]&.manual? || false }]
    end

    def dated(time)
      return nil if time.blank?

      { paid_on: time.to_date, plan: nil, cash: false }
    end
  end
end
