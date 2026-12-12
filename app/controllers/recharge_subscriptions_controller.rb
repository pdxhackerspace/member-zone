class RechargeSubscriptionsController < AuthenticatedController
  before_action -> { require_privilege!(:'add_ons.assign') }

  def link
    subscription = RechargeSubscription.find(params[:id])
    user = User.lookup_by_email(params[:email])
    return redirect_back_or_to user_add_ons_path, alert: 'No member has that email.' if user.nil?

    link_subscription(subscription, user)
    redirect_to user_add_ons_path, notice: "Linked to #{user.display_name}."
  end

  private

  def link_subscription(subscription, user)
    subscription.update!(user: user)
    copy_customer_id(subscription, user)
    AddOns::PaymentReconciler.call(user)
  end

  def copy_customer_id(subscription, user)
    return if subscription.customer_id.blank? || user.recharge_customer_id.present?

    user.update!(recharge_customer_id: subscription.customer_id)
  end
end
