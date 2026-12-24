require 'test_helper'

module Recharge
  class StandingAuditTest < ActiveSupport::TestCase
    test 'a healthy paying member produces no findings' do
      user = recharge_member('audit-healthy')
      RechargeSubscription.create!(recharge_id: "sub-#{user.id}", status: 'ACTIVE', user: user,
                                   customer_id: user.recharge_customer_id, next_charge_at: 10.days.from_now,
                                   last_synced_at: Time.current)

      findings = StandingAudit.call.select { |finding| finding.user == user }

      assert_empty findings
    end

    test 'a paying Recharge member with no active subscription is a finding' do
      user = recharge_member('audit-none')

      kinds = StandingAudit.call.select { |finding| finding.user == user }.map(&:kind)

      assert_includes kinds, :no_active_subscription
    end

    test 'an active subscription with a stale next charge is a finding' do
      user = recharge_member('audit-stale')
      RechargeSubscription.create!(recharge_id: "sub-#{user.id}", status: 'ACTIVE', user: user,
                                   customer_id: user.recharge_customer_id, next_charge_at: 10.days.ago,
                                   last_synced_at: Time.current)

      kinds = StandingAudit.call.select { |finding| finding.user == user }.map(&:kind)

      assert_includes kinds, :stale_next_charge
    end

    test 'an active subscription with an unresolved issue is a finding' do
      user = recharge_member('audit-fail')
      RechargeSubscription.create!(recharge_id: "sub-#{user.id}", status: 'ACTIVE', user: user,
                                   customer_id: user.recharge_customer_id, next_charge_at: 10.days.from_now,
                                   last_synced_at: Time.current)
      RechargeChargeIssue.create!(recharge_id: "ch-#{user.id}", user: user, customer_id: user.recharge_customer_id,
                                  status: 'ERROR', attempts: 2)

      kinds = StandingAudit.call.select { |finding| finding.user == user }.map(&:kind)

      assert_includes kinds, :active_but_failing
    end

    test 'a queued charge is not treated as a payment failure' do
      user = recharge_member('audit-queued')
      RechargeSubscription.create!(recharge_id: "sub-#{user.id}", status: 'ACTIVE', user: user,
                                   customer_id: user.recharge_customer_id, next_charge_at: 10.days.from_now,
                                   last_synced_at: Time.current)
      RechargeChargeIssue.create!(recharge_id: "ch-#{user.id}", user: user, customer_id: user.recharge_customer_id,
                                  status: 'QUEUED', attempts: 0)

      kinds = StandingAudit.call.select { |finding| finding.user == user }.map(&:kind)

      assert_not_includes kinds, :active_but_failing
    end

    test 'an active subscription not seen recently is a finding' do
      user = recharge_member('audit-unseen')
      RechargeSubscription.create!(recharge_id: "sub-#{user.id}", status: 'ACTIVE', user: user,
                                   customer_id: user.recharge_customer_id, next_charge_at: 10.days.from_now,
                                   last_synced_at: 10.days.ago)

      kinds = StandingAudit.call.select { |finding| finding.user == user }.map(&:kind)

      assert_includes kinds, :unseen_subscription
    end

    private

    def recharge_member(authentik_id)
      User.create!(
        authentik_id: authentik_id,
        full_name: authentik_id.titleize,
        email: "#{authentik_id}@example.com",
        payment_type: 'recharge',
        membership_state: 'current_member',
        dues_due_at: 20.days.from_now,
        recharge_customer_id: "cust-#{authentik_id}"
      )
    end
  end
end
