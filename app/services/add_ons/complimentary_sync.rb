module AddOns
  # Group membership turns the complimentary flag on or off for add-ons the member
  # already holds. It does not assign an add-on. A change emails the member.
  class ComplimentarySync
    def self.call(user, groups:)
      new(user, groups).call
    end

    def self.add_on(add_on, group_ids:)
      groups = ApplicationGroup.where(id: group_ids)
      add_on.user_add_ons.holding.find_each { |holding| call(holding.user, groups: groups) }
    end

    def initialize(user, groups)
      @user = user
      @group_ids = Array(groups).map(&:id)
    end

    def call
      return if @user.nil? || @group_ids.empty?

      changed = false
      holdings.each { |holding| changed = true if apply(holding) }
      PaymentReconciler.call(@user) if changed
    end

    private

    def holdings
      add_on_ids = ApplicationRecord.uncached do
        AddOnComplimentaryGroup.where(application_group_id: @group_ids).distinct.pluck(:add_on_id)
      end
      return [] if add_on_ids.empty?

      @user.user_add_ons.holding.where(add_on_id: add_on_ids).to_a
    end

    def apply(holding)
      wanted = holding.add_on.complimentary_for?(@user)
      return false if holding.complimentary? == wanted

      before = Activity.snapshot(holding)
      holding.allow_missing_plan = true
      holding.update!(complimentary: wanted)
      Activity.new(holding, nil).changed(before)
      true
    end
  end
end
