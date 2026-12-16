require 'test_helper'
require Rails.root.join('db/migrate/20261210180000_add_parking_clear_link_to_parking_emails')

class AddParkingClearLinkToParkingEmailsTest < ActiveSupport::TestCase
  setup do
    @migration = AddParkingClearLinkToParkingEmails.new
    @migration.verbose = false
    EmailTemplate.where(key: AddParkingClearLinkToParkingEmails::KEYS + ['application_received']).delete_all
    @permit = template('parking_permit_issued', '<p>Keep this copy.</p>', 'Keep this copy.')
    @ticket = template('parking_ticket_final_reminder', '<p>Already {{parking_clear_html}} here.</p>', 'Already.')
    @other = template('application_received', '<p>Not parking.</p>', 'Not parking.')
  end

  test 'appends the variables once and leaves other templates alone' do
    @migration.up
    @migration.up

    @permit.reload
    assert_equal 1, @permit.body_html.scan('{{parking_clear_html}}').size
    assert_includes @permit.body_html, '<p>Keep this copy.</p>'
    assert_includes @permit.body_text, '{{parking_clear_text}}'
    assert_equal '<p>Already {{parking_clear_html}} here.</p>', @ticket.reload.body_html
    assert_equal '<p>Not parking.</p>', @other.reload.body_html
  end

  test 'down removes the appended variables' do
    @migration.up
    @migration.down

    assert_equal '<p>Keep this copy.</p>', @permit.reload.body_html
    assert_equal 'Keep this copy.', @permit.body_text
    assert_includes @ticket.reload.body_html, '{{parking_clear_html}}'
  end

  private

  def template(key, html, text)
    EmailTemplate.create!(
      key: key, name: key, subject: 'Subject', body_html: html, body_text: text, enabled: true
    )
  end
end
