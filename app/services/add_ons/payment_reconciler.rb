module AddOns
  # Applies payment coverage for one member. Idempotent. Never ends a holding and never
  # moves membership state. A holding that was paid and is no longer covered becomes
  # lapsed; one that was never covered becomes unpaid. The member is emailed once when
  # payment stops.
  class PaymentReconciler
    def self.call(user, dry_run: false)
      return [] if user.nil?

      new(user, dry_run: dry_run).call
    end

    def self.affected_user_ids
      ids = UserAddOn.where.not(payment_status: 'not_tracked').distinct.pluck(:user_id)
      ids |= RechargeSubscription.where.not(user_id: nil).distinct.pluck(:user_id)
      ids | User.where('unclaimed_add_on_payments_count > 0').pluck(:id)
    end

    def initialize(user, dry_run:)
      @user = user
      @dry_run = dry_run
    end

    def call
      return plan.changes if @dry_run

      @user.with_lock { apply(PaymentCoverage.for(preloaded)) }
    end

    private

    def plan
      PaymentCoverage.for(preloaded)
    end

    def preloaded
      @user.user_add_ons.includes(:add_on).load
      @user.recharge_subscriptions.includes(recharge_product: :entitlements).load
      @user
    end

    def apply(result)
      result.updates.each { |update| apply_update(update) }
      write_surplus(result.surplus)
      result.changes
    end

    def apply_update(update)
      holding = update.holding
      return if unchanged?(holding, update)

      from = holding.payment_status
      assign_status(holding, update, from)
      holding.save!
      return if from == update.status

      journal(holding, from, update.status)
      Notifier.payment_lapsed(holding) if update.status == 'lapsed'
    end

    def unchanged?(holding, update)
      holding.payment_status == update.status && holding.recharge_subscription_id == update.subscription_id
    end

    def assign_status(holding, update, from)
      holding.payment_status = update.status
      holding.recharge_subscription_id = update.subscription_id
      holding.payment_status_changed_at = Time.current if from != update.status
    end

    def write_surplus(surplus)
      return if @user.unclaimed_add_on_payments_count == surplus

      @user.update!(unclaimed_add_on_payments_count: surplus)
    end

    def journal(holding, from, to)
      Journal.create!(
        user: @user,
        actor_user: Current.actor,
        action: 'add_on_payment_changed',
        changes_json: {
          'Add-on' => holding.add_on.name,
          'Payment status' => { 'from' => from, 'to' => to }
        },
        changed_at: Time.current,
        highlight: to.in?(%w[lapsed unpaid])
      )
    end
  end
end
