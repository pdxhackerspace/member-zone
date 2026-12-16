module AddOns
  # Edits the identifier, unit, notes, or payment option on a holding. A plan change on an
  # active row moves the supplementary-plan projection with it.
  class Update
    def self.call(user_add_on, attrs, by: nil)
      new(user_add_on, attrs, by).call
    end

    def initialize(user_add_on, attrs, by)
      @user_add_on = user_add_on
      @attrs = attrs
      @by = by
      @previous_plan = user_add_on.membership_plan
    end

    def call
      before = Activity.snapshot(@user_add_on)
      was_active = @user_add_on.active?
      @user_add_on.assign_attributes(@attrs)
      return @user_add_on unless @user_add_on.valid?

      UserAddOn.transaction do
        @user_add_on.save!
        sync_plans!(was_active)
        Activity.new(@user_add_on, @by).changed(before)
        PaymentReconciler.call(@user_add_on.user)
      end
      @user_add_on
    rescue ActiveRecord::RecordInvalid, ActiveRecord::RecordNotUnique
      @user_add_on
    end

    private

    def sync_plans!(was_active)
      return unless was_active

      SupplementaryPlans.release_plan!(@user_add_on.user, @previous_plan, except: @user_add_on)
      SupplementaryPlans.attach!(@user_add_on)
    end
  end
end
