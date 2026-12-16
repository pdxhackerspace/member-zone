module AddOns
  # Counts for the admin dashboard. Each count is one indexed query.
  class PaymentAttention
    Counts = Data.define(:lapsed, :unpaid_past_grace, :unclaimed_members, :unmapped_products, :unlinked_subscriptions)

    def self.call
      new.counts
    end

    def counts
      Counts.new(
        lapsed: lapsed_count,
        unpaid_past_grace: unpaid_past_grace_count,
        unclaimed_members: unclaimed_members_count,
        unmapped_products: unmapped_products_count,
        unlinked_subscriptions: unlinked_subscriptions_count
      )
    end

    private

    def lapsed_count
      UserAddOn.active.where(payment_status: 'lapsed').count
    end

    def unpaid_past_grace_count
      cutoff = MembershipSetting.add_on_payment_grace_days.days.ago
      UserAddOn.active.where(payment_status: 'unpaid').where(payment_status_changed_at: ..cutoff).count
    end

    def unclaimed_members_count
      User.where('unclaimed_add_on_payments_count > 0').count
    end

    def unmapped_products_count
      RechargeProduct.unmapped.where(id: RechargeSubscription.active.select(:recharge_product_id)).distinct.count
    end

    def unlinked_subscriptions_count
      RechargeSubscription.unlinked.count
    end
  end
end
