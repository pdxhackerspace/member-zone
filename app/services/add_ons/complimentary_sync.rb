module AddOns
  # Group membership turns the complimentary flag on or off for add-ons the member
  # already holds. It does not assign an add-on. A change emails the member.
  # A staff grant stays until that member's coverage by a linked group changes.
  class ComplimentarySync
    def self.call(user, groups:, previously_covered: nil)
      expanded = ApplicationGroup.with_sync_dependents(groups)
      new(user, expanded, previously_covered).apply_membership
    end

    def self.add_on(add_on, previous_group_ids:)
      current_ids = add_on.complimentary_groups.reload.ids
      return if previous_group_ids.sort == current_ids.sort

      add_on.user_add_ons.holding.find_each do |holding|
        sync_coverage(holding, was: covered?(holding.user, previous_group_ids),
                               now: covered?(holding.user, current_ids))
      end
    end

    def self.group_removed(add_on, group, member_ids:)
      remaining = add_on.complimentary_group_ids - [group.id]
      add_on.user_add_ons.holding.find_each do |holding|
        next unless holding.complimentary? && was_member?(group, holding.user, member_ids)
        next if covered?(holding.user, remaining)

        update_holding(holding, false)
      end
    end

    def self.was_member?(group, user, member_ids)
      return member_ids.include?(user.id) if group.member_source == 'manual'

      group.covers?(user)
    end

    def self.definition_changed(group)
      affected_ids = ApplicationGroup.with_sync_dependents([group]).pluck(:id)
      add_on_ids = AddOnComplimentaryGroup.where(application_group_id: affected_ids).distinct.pluck(:add_on_id)
      AddOn.where(id: add_on_ids).find_each do |add_on|
        add_on.user_add_ons.holding.find_each { |holding| sync_definition(holding, group, affected_ids) }
      end
    end

    def self.sync_definition(holding, group, affected_ids)
      user = holding.user
      linked_ids = holding.add_on.complimentary_group_ids
      unaffected = linked_ids - affected_ids
      now = covered?(user, linked_ids)
      was = (linked_ids.intersect?(affected_ids) && group.covered_before_definition_change?(user)) ||
            covered?(user, unaffected)
      sync_coverage(holding, was: was, now: now)
    end

    def self.sync_coverage(holding, was:, now:)
      update_holding(holding, true) if now && !holding.complimentary?
      update_holding(holding, false) if was && !now && holding.complimentary?
    end

    def self.covered?(user, group_ids)
      return false if group_ids.blank?

      ApplicationGroup.where(id: group_ids).any? { |group| group.covers?(user) }
    end

    def self.update_holding(holding, wanted)
      return false if holding.complimentary? == wanted

      previous_plan = holding.membership_plan
      before = Activity.snapshot(holding)
      holding.allow_missing_plan = true
      holding.update!(complimentary: wanted)
      SupplementaryPlans.release_plan!(holding.user, previous_plan, except: holding) if wanted
      Activity.new(holding, nil).changed(before)
      PaymentReconciler.call(holding.user)
      true
    end

    def initialize(user, groups, previously_covered)
      @user = user
      @group_ids = groups.map(&:id)
      @previously_covered = previously_covered
    end

    def apply_membership
      return if @user.nil? || @group_ids.empty?

      holdings.each { |holding| sync_holding(holding) }
    end

    private

    def sync_holding(holding)
      linked_ids = holding.add_on.complimentary_group_ids
      changed_ids = @group_ids & linked_ids
      return if changed_ids.empty?

      self.class.sync_coverage(holding, was: was_covered?(linked_ids, changed_ids),
                                        now: self.class.covered?(@user, linked_ids))
    end

    def was_covered?(linked_ids, changed_ids)
      unchanged = linked_ids - changed_ids
      was_changed = @previously_covered.nil? ? changed_group_covered_before?(changed_ids) : @previously_covered
      was_changed || self.class.covered?(@user, unchanged)
    end

    def changed_group_covered_before?(changed_ids)
      ApplicationGroup.where(id: changed_ids).any? { |group| group.covered_before?(@user) }
    end

    def holdings
      add_on_ids = ApplicationRecord.uncached do
        AddOnComplimentaryGroup.where(application_group_id: @group_ids).distinct.pluck(:add_on_id)
      end
      return [] if add_on_ids.empty?

      @user.user_add_ons.holding.where(add_on_id: add_on_ids).to_a
    end
  end
end
