module AddOns
  # Ending a holding. Pending and active both close this way; the row stays.
  class Release
    def self.call(user_add_on, by: nil)
      new(user_add_on, by).call
    end

    def initialize(user_add_on, by)
      @user_add_on = user_add_on
      @by = by
    end

    def call
      unless @user_add_on.holding?
        @user_add_on.errors.add(:status, 'is already closed')
        return @user_add_on
      end

      before = Activity.snapshot(@user_add_on)
      was_active = @user_add_on.active?
      UserAddOn.transaction do
        @user_add_on.update!(status: 'ended', ended_on: Date.current)
        SupplementaryPlans.detach!(@user_add_on) if was_active
        Activity.new(@user_add_on, @by).removed(before)
        PaymentReconciler.call(@user_add_on.user)
      end
      @user_add_on
    end
  end
end
