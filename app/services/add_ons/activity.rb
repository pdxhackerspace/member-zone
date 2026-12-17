module AddOns
  # Journal and member email for an add-on landing on an account, changing, or leaving.
  # The journal names every field that moved. Notes stay in the journal and out of the email.
  class Activity
    MEMBER_KEYS = {
      'Identifier' => :identifier_label,
      'Payment' => :payment_label,
      'Cost' => :cost_label
    }.freeze

    def self.snapshot(holding)
      {
        'Add-on' => holding.add_on.name,
        'Identifier' => holding.display_identifier.presence,
        'Payment' => (holding.complimentary? ? 'Complimentary' : holding.membership_plan&.name),
        'Cost' => holding.cost_label,
        'Status' => holding.status.to_s.humanize,
        'Notes' => holding.notes.presence
      }
    end

    def initialize(holding, by)
      @holding = holding
      @by = by
    end

    def added
      journal('add_on_added', snapshot.transform_values { nil }, snapshot)
      Notifier.added(@holding) if @holding.active?
    end

    def changed(before)
      return if diff(before, snapshot).empty?

      journal('add_on_changed', before, snapshot)
      lines = member_lines(before, snapshot)
      Notifier.changed(@holding, lines) if lines.any?
    end

    def removed(before)
      journal('add_on_removed', before, snapshot)
      Notifier.removed(@holding)
    end

    def approved(before)
      journal('add_on_approved', before, snapshot)
      Notifier.approved(@holding)
    end

    def declined(before)
      journal('add_on_declined', before, snapshot)
      Notifier.declined(@holding)
    end

    private

    def snapshot
      self.class.snapshot(@holding)
    end

    def journal(action, before, after)
      Journal.create!(
        user: @holding.user,
        actor_user: Current.actor || @by,
        action: action,
        changes_json: payload(before, after),
        changed_at: Time.current,
        highlight: true
      )
    end

    def payload(before, after)
      changes = diff(before, after)
      %w[Add-on Identifier].each do |key|
        value = after[key]
        next if value.blank? || changes.key?(key)

        changes[key] = { 'from' => value, 'to' => value }
      end
      changes
    end

    def diff(before, after)
      (before.keys | after.keys).each_with_object({}) do |key, changes|
        next if before[key] == after[key]

        changes[key] = { 'from' => before[key], 'to' => after[key] }
      end
    end

    def member_lines(before, after)
      MEMBER_KEYS.filter_map do |key, label|
        next if before[key] == after[key]

        "#{send(label)}: #{display(before[key])} → #{display(after[key])}"
      end
    end

    def identifier_label
      @holding.add_on.identifier_label.presence || 'Identifier'
    end

    def payment_label
      'Payment'
    end

    def cost_label
      'Cost'
    end

    def display(value)
      value.presence || 'none'
    end
  end
end
