module AddOns
  # Walks every member the nightly job would, for the rake task and its dry-run twin.
  # The rake task prints the lines. This object only collects them.
  class PaymentReconcileRunner
    def self.call(dry_run:)
      new(dry_run: dry_run).call
    end

    def initialize(dry_run:)
      @dry_run = dry_run
    end

    def call
      lines = [banner]
      count = 0
      User.where(id: PaymentReconciler.affected_user_ids).find_each do |user|
        count += append(lines, user)
      end
      lines << ''
      lines << "#{count} #{'change'.pluralize(count)}."
      lines
    end

    private

    def banner
      @dry_run ? 'Preview only. Nothing will be written.' : 'Reconciling add-on payments...'
    end

    def append(lines, user)
      changes = PaymentReconciler.call(user, dry_run: @dry_run)
      return 0 if changes.empty?

      lines << "#{user.display_name}:"
      changes.each { |line| lines << "  #{line}" }
      changes.size
    end
  end
end
