module AddOns
  # The payment option, unit and identifier a request form posts.
  module Choice
    module_function

    def from(raw)
      complimentary = ActiveModel::Type::Boolean.new.cast(raw[:complimentary]).present?
      {
        plan: complimentary ? nil : MembershipPlan.find_by(id: raw[:membership_plan_id].presence),
        complimentary: complimentary,
        unit: AddOnUnit.find_by(id: raw[:add_on_unit_id].presence),
        identifier: raw[:identifier],
        notes: raw[:notes]
      }
    end
  end
end
