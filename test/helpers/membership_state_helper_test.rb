require 'test_helper'

class MembershipStateHelperTest < ActionView::TestCase
  include MembershipStateHelper

  # The membership card's renewal line is wrong for someone who cancelled: the subscription
  # will not renew, and showing the date as a payment — worse, as an overdue one — asks
  # them for money they already told us they were done paying.
  # Pinned mid-year: the card adds the year to a date in another year, so "45 days from now"
  # and "3 months ago" would otherwise fail near either end of the year.
  test 'a cancelled member still covered by their payment sees when access ends' do
    travel_to Time.zone.local(2026, 6, 15, 12)
    access_until = 45.days.from_now
    user = member(state: 'cancelled_member', dues_due_at: access_until)

    phrase, note = member_cancellation_line(user)

    assert_equal "Active until #{access_until.strftime('%b %-d')}", phrase
    assert_equal 'in 45 days', note
  end

  test 'a cancellation whose date has passed reads as ended' do
    travel_to Time.zone.local(2026, 6, 15, 12)
    access_until = 3.months.ago
    user = member(state: 'inactive_member', dues_due_at: access_until)

    phrase, note = member_cancellation_line(user)

    assert_equal "Ended #{access_until.strftime('%b %-d')}", phrase
    assert_nil note
  end

  test 'a cancellation in a previous year is dated with the year' do
    access_until = 2.years.ago
    user = member(state: 'inactive_member', dues_due_at: access_until)

    assert_equal "Ended #{access_until.strftime('%b %-d, %Y')}", member_cancellation_line(user).first
  end

  test 'a cancelled member with nothing counting down says so rather than inventing a date' do
    user = member(state: 'cancelled_member', dues_due_at: nil)

    assert_equal ['No end date on record', nil], member_cancellation_line(user)
  end

  # The card falls back to its ordinary renewal line when there is no cancellation to show.
  test 'a paying member gets no cancellation line' do
    assert_nil member_cancellation_line(member(state: 'current_member', dues_due_at: 1.month.from_now))
  end

  test 'a member who lapsed without cancelling gets no cancellation line' do
    user = member(state: 'inactive_member', dues_due_at: 2.months.ago)
    user.update_columns(membership_cancelled_at: nil)

    assert_nil member_cancellation_line(user.reload)
  end

  test 'a sponsored member with an end date sees access through, not a payment' do
    travel_to Time.zone.local(2026, 6, 15, 12) do
      user = member(state: 'sponsored_member', dues_due_at: 10.days.from_now)

      label, phrase, note = member_dues_line(user)

      assert_equal 'Access through', label
      assert_equal 10.days.from_now.to_date.strftime('%b %-d'), phrase
      assert_equal 'in 10 days', note
      assert_nil member_cancellation_line(user)
    end
  end

  test 'a guest whose access date has passed is not called overdue' do
    travel_to Time.zone.local(2026, 6, 15, 12) do
      user = member(state: 'guest_member', dues_due_at: 1.month.from_now)
      user.update_columns(dues_due_at: 12.days.ago, membership_state: 'guest_member')

      label, _phrase, note = member_dues_line(user.reload)

      assert_equal 'Access through', label
      assert_nil note
    end
  end

  test 'a sponsored member with no end date has no dues line' do
    user = member(state: 'sponsored_member', dues_due_at: nil)

    assert_nil member_dues_line(user)
  end

  test 'a paying member whose payment date has passed is overdue' do
    travel_to Time.zone.local(2026, 6, 15, 12) do
      user = member(state: 'current_member', dues_due_at: 4.days.ago)

      label, _phrase, note = member_dues_line(user)

      assert_equal 'Next payment', label
      assert_equal '4 days overdue', note
    end
  end

  test 'a cash member sees the plan their payment used' do
    user = users(:cash_payer)
    user.cash_payments.destroy_all
    monthly = membership_plans(:monthly_standard)
    user.update!(membership_plan: monthly)
    paid_plan = MembershipPlan.create!(
      name: "Six month #{SecureRandom.hex(4)}", cost: 200, billing_frequency: 'custom_days',
      billing_period_days: 180, plan_type: 'primary', manual: true, visible: false, user: user
    )
    CashPayment.create!(
      user: user, membership_plan: paid_plan, amount: 200, paid_on: Date.new(2026, 7, 1), recorded_by: users(:one)
    )

    assert_equal paid_plan, member_card_plan(user.reload)
  end

  # A sponsorship granted after the fact says more about where they stand than the notice.
  test 'a cancellation superseded by a sponsorship is not shown' do
    user = member(state: 'cancelled_member', dues_due_at: 1.month.from_now)
    user.mark_sponsored!

    assert_predicate user, :cancellation_recorded?
    assert_nil member_cancellation_line(user)
  end

  private

  def member(state:, dues_due_at:)
    user = User.create!(
      authentik_id: "card-#{SecureRandom.hex(4)}",
      full_name: 'Card Member',
      email: "card-#{SecureRandom.hex(4)}@example.com",
      payment_type: 'recharge',
      membership_state: state,
      dues_due_at: dues_due_at
    )
    user.update_columns(membership_cancelled_at: 1.month.ago) if state.in?(%w[cancelled_member inactive_member])
    user.reload
  end
end
