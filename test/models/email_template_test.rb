require 'test_helper'

class EmailTemplateTest < ActiveSupport::TestCase
  test 'block send immediately forces send immediately off' do
    template = EmailTemplate.new(
      key: 'blocked_immediate_test',
      name: 'Blocked Immediate Test',
      subject: 'Hello',
      body_html: '<p>Hello</p>',
      body_text: 'Hello',
      send_immediately: true,
      block_send_immediately: true
    )

    assert template.valid?
    assert_not template.send_immediately?
  end

  test 'training_requested editor variables include slack handle' do
    keys = EmailTemplate.editor_variables_for('training_requested').keys

    assert_includes keys, '{{requester_slack}}'
    assert_includes keys, '{{requester_email}}'
    assert_not_includes keys, '{{days_overdue}}'
  end

  test 'default templates include slack signup reminder and legacy alias' do
    assert EmailTemplate::DEFAULT_TEMPLATES.key?('slack_signup_reminder')
    assert EmailTemplate::DEFAULT_TEMPLATES.key?('slack_signup_nag')
    assert_equal EmailTemplate::DEFAULT_TEMPLATES['slack_signup_reminder'],
                 EmailTemplate::DEFAULT_TEMPLATES['slack_signup_nag']
  end

  test 'default templates include application link reminder' do
    assert EmailTemplate::DEFAULT_TEMPLATES.key?('application_link_reminder')
  end

  test 'parking issued and reminder templates offer the clear-link variables' do
    assert_equal ParkingNotices::ClearLink::CLEAR_LINK_MAILER_ACTIONS.sort,
                 EmailTemplate::PARKING_NOTICE_EDITOR_KEYS.sort

    EmailTemplate::PARKING_NOTICE_EDITOR_KEYS.each do |key|
      variables = EmailTemplate.editor_variables_for(key).keys
      assert_includes variables, '{{parking_clear_html}}', key
      assert_includes variables, '{{parking_clear_text}}', key
      assert_not_includes variables, '{{days_overdue}}', key
    end
  end
end
