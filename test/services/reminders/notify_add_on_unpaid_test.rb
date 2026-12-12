require 'test_helper'

module Reminders
  class NotifyAddOnUnpaidTest < ActiveSupport::TestCase
    setup do
      @now = Time.zone.local(2026, 8, 5, 7, 35, 0)
      travel_to @now
      MembershipSetting.instance.update!(add_on_payment_grace_days: 7)
      set_reminder_cadence('add_on_unpaid', enabled: true, start_offset_days: 0, interval_days: 7, max_reminders: nil)
      EmailTemplate.where(key: 'add_on_payment_needed').delete_all
      EmailTemplate.create!(
        key: 'add_on_payment_needed', name: 'Add-on Payment Needed',
        subject: 'Payment needed for {{add_on_name}}',
        body_html: '<p>{{add_on_name}} {{add_on_payment_link}}</p>',
        body_text: '{{add_on_name}} {{add_on_payment_link}}',
        enabled: true, send_immediately: true
      )
      @holding = user_add_ons(:shelf_active)
    end

    teardown { travel_back }

    test 'sends nothing while the holding is still inside the grace period' do
      mark_unpaid(1.day.ago)

      assert_no_difference -> { ActionMailer::Base.deliveries.size } do
        NotifyAddOnUnpaid.call(now: @now)
      end
      assert_nil ReminderDelivery.state_for('add_on_unpaid', @holding)
    end

    test 'sends after the grace period and waits out the interval' do
      mark_unpaid(8.days.ago)

      assert_difference -> { ActionMailer::Base.deliveries.size }, 1 do
        NotifyAddOnUnpaid.call(now: @now)
      end
      assert_equal @now, ReminderDelivery.state_for('add_on_unpaid', @holding).last_sent_at
      assert_includes ActionMailer::Base.deliveries.last.to_s, 'Shelf'

      assert_no_difference -> { ActionMailer::Base.deliveries.size } do
        NotifyAddOnUnpaid.call(now: @now)
      end

      later = @now + 7.days
      travel_to later
      assert_difference -> { ActionMailer::Base.deliveries.size }, 1 do
        NotifyAddOnUnpaid.call(now: later)
      end
    end

    test 'an add-on opt-out sends nothing and does not record a delivery' do
      mark_unpaid(8.days.ago)
      NotificationOptOut.opt_out!(@holding.user, category: 'add_ons')

      assert_no_difference -> { ActionMailer::Base.deliveries.size } do
        NotifyAddOnUnpaid.call(now: @now)
      end
      assert_nil ReminderDelivery.state_for('add_on_unpaid', @holding)
    end

    test 'a new unpaid spell starts the sequence over' do
      mark_unpaid(30.days.ago)
      NotifyAddOnUnpaid.call(now: @now)
      @holding.update_columns(payment_status_changed_at: @now - 8.days)

      assert_difference -> { ActionMailer::Base.deliveries.size }, 1 do
        NotifyAddOnUnpaid.call(now: @now)
      end
    end

    private

    def mark_unpaid(changed_at)
      @holding.update_columns(payment_status: 'unpaid', payment_status_changed_at: changed_at, status: 'active')
    end
  end
end
