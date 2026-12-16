require 'test_helper'

module AddOns
  class ActivityTest < ActiveSupport::TestCase
    setup do
      @member = users(:two)
      @staff = users(:one)
      @staff.update_columns(is_admin: true)
      Current.reset
    end

    teardown { Current.reset }

    test 'taking an add-on emails the member and records what was added' do
      Request.call(user: @member, add_on: add_ons(:locker), by: @member, identifier: 'C-4')

      mail = QueuedMail.where(mailer_action: 'add_on_added').order(:id).last
      assert_equal @member, mail.recipient
      assert_includes mail.body_text, 'C-4'
      assert_includes mail.body_text, 'TBD'

      entry = journal('add_on_added')
      assert_equal @member, entry.actor_user
      assert_nil entry.changes_json.dig('Add-on', 'from')
      assert_equal 'Locker', entry.changes_json.dig('Add-on', 'to')
      assert_equal 'C-4', entry.changes_json.dig('Identifier', 'to')
      assert_equal 'Active', entry.changes_json.dig('Status', 'to')
      assert_equal 'TBD', entry.changes_json.dig('Cost', 'to')
    end

    test 'a pending request is journaled without telling the member it was added' do
      assert_no_difference -> { QueuedMail.where(mailer_action: 'add_on_added').count } do
        Request.call(user: @member, add_on: add_ons(:storage_bin), by: @member, identifier: '22')
      end

      entry = journal('add_on_added')
      assert_equal 'Pending', entry.changes_json.dig('Status', 'to')
      assert_equal '22', entry.changes_json.dig('Identifier', 'to')
    end

    test 'staff assignment names the staff member and keeps notes out of the email' do
      Request.call(user: @member, add_on: add_ons(:storage_bin), by: @staff, identifier: '30',
                   notes: 'Near the door')

      mail = QueuedMail.where(mailer_action: 'add_on_added').order(:id).last
      assert_equal @member, mail.recipient
      assert_not_includes mail.body_text, 'Near the door'

      entry = journal('add_on_added')
      assert_equal @staff, entry.actor_user
      assert_equal 'Near the door', entry.changes_json.dig('Notes', 'to')
      assert_equal 'Active', entry.changes_json.dig('Status', 'to')
    end

    test 'editing an identifier emails the old and new values and journals both' do
      holding = user_add_ons(:locker_active)

      Update.call(holding, { identifier: 'C-9' }, by: @staff)

      mail = QueuedMail.where(mailer_action: 'add_on_changed').order(:id).last
      assert_equal users(:one), mail.recipient
      assert_includes mail.body_text, 'Locker number: B-12 → C-9'

      entry = journal('add_on_changed', users(:one))
      assert_equal 'B-12', entry.changes_json.dig('Identifier', 'from')
      assert_equal 'C-9', entry.changes_json.dig('Identifier', 'to')
      assert_equal @staff, entry.actor_user
    end

    test 'a notes-only edit is journaled and does not email the member' do
      holding = user_add_ons(:locker_active)

      assert_no_difference -> { QueuedMail.where(mailer_action: 'add_on_changed').count } do
        Update.call(holding, { notes: 'By the door' }, by: @staff)
      end

      entry = journal('add_on_changed', users(:one))
      assert_equal 'By the door', entry.changes_json.dig('Notes', 'to')
      assert_equal 'Locker', entry.changes_json.dig('Add-on', 'to')
    end

    test 'removing an add-on emails the member and records the status change' do
      Release.call(user_add_ons(:locker_active), by: @staff)

      mail = QueuedMail.where(mailer_action: 'add_on_removed').order(:id).last
      assert_equal users(:one), mail.recipient
      assert_includes mail.body_text, 'B-12'
      assert_includes mail.body_text, 'no longer on your account'

      entry = journal('add_on_removed', users(:one))
      assert_equal 'Active', entry.changes_json.dig('Status', 'from')
      assert_equal 'Ended', entry.changes_json.dig('Status', 'to')
      assert_equal 'Locker', entry.changes_json.dig('Add-on', 'from')
      assert_equal 'B-12', entry.changes_json.dig('Identifier', 'to')
    end

    test 'approval journals the status change and sends the approval email' do
      assert_difference -> { QueuedMail.where(mailer_action: 'add_on_approved').count }, 1 do
        assert_no_difference -> { QueuedMail.where(mailer_action: 'add_on_added').count } do
          Approve.call(user_add_ons(:bin_pending), by: @staff)
        end
      end

      entry = journal('add_on_approved')
      assert_equal 'Pending', entry.changes_json.dig('Status', 'from')
      assert_equal 'Active', entry.changes_json.dig('Status', 'to')
      assert_equal '14', entry.changes_json.dig('Identifier', 'to')
    end

    test 'declining records that the request went from pending to declined' do
      Decline.call(user_add_ons(:bin_pending), by: @staff)

      entry = journal('add_on_declined')
      assert_equal 'Pending', entry.changes_json.dig('Status', 'from')
      assert_equal 'Declined', entry.changes_json.dig('Status', 'to')
      assert_equal '14', entry.changes_json.dig('Identifier', 'to')
    end

    test 'a member who turned off add-on emails still gets a journal entry' do
      NotificationOptOut.opt_out!(@member, category: 'add_ons')

      assert_no_difference -> { QueuedMail.where(mailer_action: 'add_on_added').count } do
        Request.call(user: @member, add_on: add_ons(:locker), by: @member, identifier: 'C-4')
      end

      assert journal('add_on_added')
    end

    private

    def journal(action, user = @member)
      Journal.where(user: user, action: action).order(:id).last
    end
  end
end
