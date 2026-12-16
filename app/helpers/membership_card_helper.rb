# The membership card's plan and date. Sponsored and guest members have an access end,
# not a bill, so a past date is never "overdue".
module MembershipCardHelper
  def member_dues_line(user)
    date = user.next_payment_date
    return nil if date.blank?

    days = (date - Date.current).to_i
    phrase = card_date(user.dues_due_at)
    return ['Access through', phrase, access_note(days)] if access_window_member?(user)

    ['Next payment', phrase, payment_note(days)]
  end

  # A cash payment can be for a longer plan than the one on the member. Show that plan
  # when it is what their coverage comes from.
  def member_card_plan(user)
    Membership::PaymentCoverage.new(user).cash_plan ||
      user.membership_plan ||
      user.supplementary_plans.ordered.first
  end

  private

  def access_window_member?(user)
    user.membership_state.in?(%w[guest_member sponsored_member]) ||
      user.effective_membership_state.in?(%w[guest_member sponsored_member])
  end

  def access_note(days)
    days.negative? ? nil : "in #{days} days"
  end

  def payment_note(days)
    days.negative? ? "#{days.abs} days overdue" : "in #{days} days"
  end
end
