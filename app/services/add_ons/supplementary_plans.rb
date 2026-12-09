module AddOns
  # user_add_ons.membership_plan_id is what an add-on costs. The supplementary-plan
  # join is a projection of the active rows, kept only while one of them still uses it.
  module SupplementaryPlans
    module_function

    def attach!(user_add_on)
      plan = user_add_on.membership_plan
      return unless user_add_on.active? && plan

      UserSupplementaryPlan.find_or_create_by!(user: user_add_on.user, membership_plan: plan)
    end

    def detach!(user_add_on)
      release_plan!(user_add_on.user, user_add_on.membership_plan, except: user_add_on)
    end

    def release_plan!(user, plan, except:)
      return if plan.nil?
      return if user.user_add_ons.active.where(membership_plan: plan).where.not(id: except.id).exists?

      user.user_supplementary_plans.where(membership_plan: plan).destroy_all
    end
  end
end
