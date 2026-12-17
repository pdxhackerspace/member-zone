module AddOns
  # What one member's active Shopify subscriptions pay for, and which holdings that covers.
  # Claims of a plan that any product maps to are tracked. A complimentary holding is
  # not a claim, and everything else is not tracked.
  # Oldest holdings are covered first. Surplus units are paid-for add-ons nobody has claimed.
  class PaymentCoverage
    Update = Data.define(:holding, :status, :subscription_id)
    Result = Data.define(:updates, :surplus, :changes)

    def self.for(user)
      new(user).build
    end

    def initialize(user)
      @user = user
    end

    def build
      updates = claim_updates + untracked_updates
      Result.new(updates: updates, surplus: surplus, changes: changes_for(updates))
    end

    private

    def claim_updates
      claims.group_by { |holding| plan_id_for(holding) }.flat_map do |plan_id, holdings|
        cover(holdings.sort_by { |holding| [holding.created_at, holding.id] }, pools[plan_id] || [])
      end
    end

    def cover(holdings, pool)
      holdings.map do |holding|
        source = pool.find { |entry| entry[:remaining].positive? }
        status = source ? 'paid' : unpaid_status(holding)
        source[:remaining] -= 1 if source
        Update.new(holding: holding, status: status, subscription_id: source&.dig(:subscription_id))
      end
    end

    def unpaid_status(holding)
      holding.payment_paid? || holding.payment_lapsed? ? 'lapsed' : 'unpaid'
    end

    def untracked_updates
      claimed_ids = claims.map(&:id)
      @user.user_add_ons.reject { |holding| claimed_ids.include?(holding.id) }.map do |holding|
        Update.new(holding: holding, status: 'not_tracked', subscription_id: nil)
      end
    end

    def claims
      @claims ||= @user.user_add_ons.select(&:active?).reject(&:complimentary?)
                       .select { |holding| plan_id_for(holding) }
    end

    def plan_id_for(holding)
      entitled_plans[[holding.add_on_id, holding.membership_plan_id]]
    end

    def entitled_plans
      @entitled_plans ||= AddOnPlan.where(id: RechargeProductEntitlement.select(:add_on_plan_id))
                                   .pluck(:add_on_id, :membership_plan_id, :id)
                                   .to_h { |add_on_id, plan_id, id| [[add_on_id, plan_id], id] }
    end

    def pools
      @pools ||= active_subscriptions.each_with_object(Hash.new { |hash, key| hash[key] = [] }) do |sub, pools|
        fill_pool(pools, sub)
      end
    end

    def fill_pool(pools, sub)
      product = sub.recharge_product
      return if product.nil? || product.ignored?

      product.entitlements.each do |entitlement|
        count = entitlement.quantity * sub.quantity
        next unless count.positive?

        pools[entitlement.add_on_plan_id] << { subscription_id: sub.id, remaining: count }
      end
    end

    def active_subscriptions
      @user.recharge_subscriptions.select(&:active?).sort_by(&:id)
    end

    def surplus
      pools.values.sum { |entries| entries.sum { |entry| entry[:remaining] } }
    end

    def changes_for(updates)
      lines = updates.filter_map { |update| status_line(update) }
      lines << surplus_line if @user.unclaimed_add_on_payments_count != surplus
      lines
    end

    def status_line(update)
      holding = update.holding
      return if holding.payment_status == update.status && holding.recharge_subscription_id == update.subscription_id

      "#{holding.add_on.name}: #{holding.payment_status} → #{update.status}"
    end

    def surplus_line
      "unclaimed payments: #{@user.unclaimed_add_on_payments_count} → #{surplus}"
    end
  end
end
