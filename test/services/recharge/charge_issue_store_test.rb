require 'test_helper'

module Recharge
  class ChargeIssueStoreTest < ActiveSupport::TestCase
    setup do
      @user = User.create!(
        authentik_id: "issue-#{SecureRandom.hex(4)}",
        full_name: 'Issue Member',
        email: "issue-#{SecureRandom.hex(4)}@example.com",
        payment_type: 'recharge',
        membership_state: 'current_member',
        recharge_customer_id: "cust-#{SecureRandom.hex(4)}"
      )
    end

    test 'an ERROR charge creates an issue and no payment' do
      recharge_id = "ch-err-#{SecureRandom.hex(4)}"
      ChargeIssueStore.upsert(error_attrs(recharge_id))

      issue = RechargeChargeIssue.find_by!(recharge_id: recharge_id)
      assert_equal @user.id, issue.user_id
      assert_equal 'ERROR', issue.status
      assert_nil issue.resolved_at
      assert_not RechargePayment.exists?(recharge_id: recharge_id)
    end

    test 'a later SUCCESS resolves the issue' do
      recharge_id = "ch-retry-#{SecureRandom.hex(4)}"
      ChargeIssueStore.upsert(error_attrs(recharge_id))
      ChargeIssueStore.resolve(recharge_id)

      assert RechargeChargeIssue.find_by!(recharge_id: recharge_id).resolved?
    end

    test 'a stale ERROR does not reopen a charge that already succeeded' do
      recharge_id = "ch-stale-#{SecureRandom.hex(4)}"
      RechargePayment.create!(recharge_id: recharge_id, status: 'SUCCESS', amount: 40, currency: 'USD',
                              processed_at: 1.day.ago, user: @user)
      ChargeIssueStore.upsert(error_attrs(recharge_id))

      issue = RechargeChargeIssue.find_by(recharge_id: recharge_id)
      assert issue.nil? || issue.resolved?
    end

    test 'a SKIPPED charge is stored resolved' do
      recharge_id = "ch-skip-#{SecureRandom.hex(4)}"
      ChargeIssueStore.upsert(error_attrs(recharge_id).merge(status: 'SKIPPED'))

      assert RechargeChargeIssue.find_by!(recharge_id: recharge_id).resolved?
    end

    private

    def error_attrs(recharge_id)
      {
        recharge_id: recharge_id,
        status: 'ERROR',
        customer_id: @user.recharge_customer_id,
        customer_email: @user.email,
        error_type: 'CARD_DECLINED',
        error_message: 'declined',
        attempts: 2,
        retry_date: 2.days.from_now,
        raw_attributes: { 'id' => recharge_id }
      }
    end
  end
end
