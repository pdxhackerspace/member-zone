module AddOns
  # Opens a holding. Immediate add-ons, and anything a staff member assigns, start active.
  # A member asking for an add-on that needs approval starts pending.
  class Request
    def self.call(...)
      new(...).call
    end

    def initialize(user:, add_on:, by:, **choice)
      @user = user
      @add_on = add_on
      @by = by
      @plan = choice[:plan]
      @complimentary = choice[:complimentary]
      @unit = choice[:unit]
      @identifier = choice[:identifier]
      @notes = choice[:notes]
    end

    def call
      record = build
      return record unless record.valid?

      UserAddOn.transaction do
        record.save!
        SupplementaryPlans.attach!(record)
        Activity.new(record, @by).added
        PaymentReconciler.call(record.user)
      end
      Notifier.requested(record)
      record
    rescue ActiveRecord::RecordNotUnique
      record.errors.add(:base, 'That identifier is already in use.')
      record
    end

    private

    def build
      @user.user_add_ons.new(
        add_on: @add_on,
        membership_plan: comped? ? nil : @plan,
        complimentary: comped?,
        add_on_unit: inventory? ? @unit : nil,
        identifier: free_text? ? @identifier : nil,
        status: opening_status,
        started_on: (Date.current if opening_status == 'active'),
        approved_by: (assigned_by_staff? ? @by : nil),
        notes: @notes
      )
    end

    def opening_status
      @add_on.immediate? || assigned_by_staff? ? 'active' : 'pending'
    end

    def assigned_by_staff?
      @by&.can?(:'add_ons.assign')
    end

    # Members cannot comp themselves. A posted flag is ignored unless staff assigned it.
    def staff_complimentary?
      assigned_by_staff? && @complimentary.present?
    end

    def comped?
      staff_complimentary? || @add_on.complimentary_for?(@user)
    end

    def inventory?
      @add_on.identifier_inventory?
    end

    def free_text?
      @add_on.identifier_free_text?
    end
  end
end
