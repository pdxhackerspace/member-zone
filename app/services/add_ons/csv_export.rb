require 'csv'

module AddOns
  class CsvExport
    HEADERS = %w[Member Email Add-on Category Identifier Plan Cost Status Since Ended Notes].freeze

    def self.generate(relation)
      CSV.generate do |csv|
        csv << HEADERS
        relation.each { |row| csv << line(row) }
      end
    end

    def self.line(row)
      [
        row.user.display_name,
        row.user.email,
        row.add_on.name,
        row.add_on.category,
        row.display_identifier,
        row.membership_plan&.name || 'Free',
        row.cost_label,
        row.status.humanize,
        row.started_on,
        row.ended_on,
        row.notes
      ]
    end
  end
end
