class AddParkingClearLinkToParkingEmails < ActiveRecord::Migration[8.1]
  KEYS = %w[
    parking_permit_issued parking_ticket_issued
    parking_permit_expiring_soon parking_ticket_expiring_soon
    parking_permit_expired parking_ticket_expired
    parking_permit_overdue_reminder parking_ticket_overdue_reminder
    parking_permit_final_reminder parking_ticket_final_reminder
  ].freeze

  # Appended, so an admin who reworded the email keeps their copy. chr(10) is the newline
  # around the variable; it is written in SQL so squishing this statement cannot eat it.
  def up
    execute(<<~SQL.squish)
      UPDATE email_templates
      SET body_html = body_html || chr(10) || '{{parking_clear_html}}' || chr(10),
          body_text = body_text || chr(10) || '{{parking_clear_text}}' || chr(10),
          updated_at = NOW()
      WHERE key IN (#{quoted_keys})
        AND body_html NOT LIKE '%{{parking_clear_html}}%'
    SQL
  end

  def down
    execute(<<~SQL.squish)
      UPDATE email_templates
      SET body_html = REPLACE(body_html, chr(10) || '{{parking_clear_html}}' || chr(10), ''),
          body_text = REPLACE(body_text, chr(10) || '{{parking_clear_text}}' || chr(10), ''),
          updated_at = NOW()
      WHERE key IN (#{quoted_keys})
    SQL
  end

  private

  def quoted_keys
    KEYS.map { |key| connection.quote(key) }.join(', ')
  end
end
