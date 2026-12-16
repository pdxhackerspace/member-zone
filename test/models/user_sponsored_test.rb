require 'test_helper'

class UserSponsoredTest < ActiveSupport::TestCase
  # ─── Scope ─────────────────────────────────────────────────────────

  test 'is_sponsored scope returns only sponsored users' do
    sponsored = create_user(membership_state: 'sponsored_member')
    regular = create_user(is_sponsored: false)

    assert_includes User.is_sponsored, sponsored
    assert_not_includes User.is_sponsored, regular
  end

  test 'is_sponsored defaults to false' do
    user = User.new(authentik_id: 'sp-default', full_name: 'Default Test', payment_type: 'unknown')
    assert_not user.is_sponsored?
  end

  # ─── Access ────────────────────────────────────────────────────────
  #
  # Sponsorship is a membership state, not a flag layered over one. mark_sponsored! sets
  # both, so the flag and the state move together.

  test 'sponsoring a member activates them whatever their dues history' do
    user = create_user(membership_state: 'inactive_member')

    user.mark_sponsored!

    assert user.active?
    assert user.is_sponsored?
    assert_equal 'sponsored_member', user.membership_state
  end

  test 'a sponsored member has no dues to fall behind on' do
    user = create_user(membership_state: 'sponsored_member', last_payment_date: 3.years.ago.to_date)

    assert user.active?
    assert_equal 'current', user.dues_status
  end

  test 'ending a sponsorship re-evaluates access' do
    user = create_user(membership_state: 'sponsored_member')
    assert user.active?

    user.unmark_sponsored!

    assert_not user.active?, 'with no payment history there is nothing left to keep them active'
    assert_not user.is_sponsored?
  end

  test 'ending a sponsorship keeps a member whose payments are current' do
    user = create_user(membership_state: 'sponsored_member', last_payment_date: Date.current)

    user.unmark_sponsored!

    assert user.active?
    assert_equal 'current_member', user.membership_state
  end

  test 'sponsoring a member clears a leftover payment date' do
    user = create_user(membership_state: 'current_member', payment_type: 'paypal', dues_due_at: 1.month.from_now)

    user.mark_sponsored!

    assert_nil user.dues_due_at
    assert_equal 'sponsored_member', user.membership_state
  end

  test 'sponsoring a guest keeps the access end already chosen' do
    user = create_user(membership_state: 'guest_member', payment_type: 'inactive', dues_due_at: 3.months.from_now)
    kept = user.dues_due_at

    user.mark_sponsored!

    assert_in_delta kept.to_i, user.reload.dues_due_at.to_i, 1
  end

  test 'sponsoring with a duration keeps that end date' do
    user = create_user(membership_state: 'current_member', dues_due_at: 1.week.from_now)
    user.sponsored_guest_duration_months = 6

    user.mark_sponsored!

    assert_operator user.dues_due_at, :>, 5.months.from_now
    assert_operator user.dues_due_at, :<, 7.months.from_now
  end

  test 'ending a sponsorship uses a later payment instead of the stale due date' do
    plan = membership_plans(:monthly_standard)
    user = create_user(
      membership_state: 'sponsored_member', payment_type: 'sponsored', membership_plan: plan,
      dues_due_at: Time.zone.local(2026, 10, 5), last_payment_date: Date.new(2026, 12, 5)
    )
    user.paypal_payments.create!(
      paypal_id: "PP-#{SecureRandom.hex(4)}", transaction_time: Time.zone.local(2026, 12, 5, 12),
      amount: 50, currency: 'USD', status: 'Completed'
    )

    user.unmark_sponsored!

    assert_equal 'current_member', user.membership_state
    assert_equal Date.new(2027, 1, 5), user.dues_due_at.to_date
    assert_not user.is_sponsored?
  end

  # Somebody else covers a sponsored member, so 'sponsored' is their payment type rather
  # than a gap in our records. Leaving it unknown put them in the report for members
  # nobody is billing by accident.
  test 'a sponsored member pays by sponsorship' do
    user = create_user(membership_state: 'sponsored_member')

    assert_equal 'sponsored', user.payment_type
  end

  test 'is_sponsored follows the state even when set by hand' do
    sponsored = create_user(membership_state: 'sponsored_member')
    sponsored.update!(is_sponsored: false)

    assert sponsored.reload.is_sponsored?

    current = create_user(membership_state: 'current_member', is_sponsored: true)

    assert_not current.is_sponsored?
  end

  test 'the payment type follows the state even when set by hand' do
    user = create_user(membership_state: 'sponsored_member')

    user.update!(payment_type: 'unknown')

    assert_equal 'sponsored', user.reload.payment_type
  end

  # A sponsored member turning up in a PayPal sync has not started paying their own
  # dues — the sponsorship is still what covers them.
  test 'a linked payment does not take the sponsorship over' do
    user = create_user(membership_state: 'sponsored_member')
    user.paypal_payments.create!(paypal_id: "PP-#{SecureRandom.hex(4)}", transaction_time: 1.day.ago,
                                 amount: 40.0, currency: 'USD', status: 'Completed')

    assert_equal 'sponsored', user.reload.payment_type
    assert_equal 'sponsored_member', user.membership_state
  end

  test 'a deceased member is inactive even when sponsored' do
    user = create_user(membership_state: 'sponsored_member', payment_type: 'paypal')

    user.mark_deceased!

    assert_not user.active?, 'deceased member should be inactive even when sponsored'
    assert_equal 'inactive', user.payment_type
  end

  # ─── Journal entry for sponsorship ─────────────────────────────────

  test 'manually marking as sponsored creates a journal entry' do
    user = create_user(membership_state: 'inactive_member')
    initial_count = user.journals.count

    user.mark_sponsored!

    assert_operator user.journals.count, :>, initial_count,
                    'Manual sponsorship should create a journal entry'
  end

  test 'removing sponsorship creates a journal entry' do
    user = create_user(membership_state: 'sponsored_member')
    initial_count = user.journals.count

    user.unmark_sponsored!

    assert_operator user.journals.count, :>, initial_count,
                    'Removing sponsorship should create a journal entry'
  end

  private

  def create_user(attrs = {})
    defaults = {
      authentik_id: "sponsored-test-#{SecureRandom.hex(4)}",
      full_name: "Sponsored Test #{SecureRandom.hex(4)}",
      payment_type: 'unknown',
      is_sponsored: false
    }
    User.create!(defaults.merge(attrs))
  end
end
