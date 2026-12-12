module AddOns
  class Approve
    def self.call(user_add_on, by:)
      new(user_add_on, by).call
    end

    def initialize(user_add_on, by)
      @user_add_on = user_add_on
      @by = by
    end

    def call
      unless @user_add_on.pending?
        @user_add_on.errors.add(:status, 'can only be approved while pending')
        return @user_add_on
      end

      before = Activity.snapshot(@user_add_on)
      UserAddOn.transaction do
        @user_add_on.update!(status: 'active', approved_by: @by, started_on: @user_add_on.started_on || Date.current)
        SupplementaryPlans.attach!(@user_add_on)
        Activity.new(@user_add_on, @by).approved(before)
        PaymentReconciler.call(@user_add_on.user)
      end
      @user_add_on
    rescue ActiveRecord::RecordInvalid, ActiveRecord::RecordNotUnique
      @user_add_on
    end
  end
end
