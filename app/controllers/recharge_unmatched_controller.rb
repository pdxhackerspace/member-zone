class RechargeUnmatchedController < AuthenticatedController
  include Pagy::Method

  before_action -> { require_privilege!(:'payments.view') }, only: :index
  before_action -> { require_privilege!(:'payments.link') }, only: :link

  def index
    @subscriptions = RechargeSubscription.where(user_id: nil).ordered
    @issues = RechargeChargeIssue.unmatched.order(updated_at: :desc)
    @max_retries = RechargeChargeIssue.max_retries.includes(:user).order(updated_at: :desc)
    @retrying = RechargeChargeIssue.retrying.includes(:user).order(updated_at: :desc)
    @subscription_count = @subscriptions.count
    @issue_count = @issues.count
  end

  def link
    user = User.lookup_by_email(params[:email])
    return redirect_to recharge_unmatched_path, alert: 'No member has that email.' if user.nil?

    customer_id = customer_id_from_params
    return redirect_to recharge_unmatched_path, alert: 'That record has no Recharge customer id.' if customer_id.blank?

    Recharge::UnmatchedLinker.call(user: user, customer_id: customer_id)
    redirect_to recharge_unmatched_path, notice: "Linked to #{user.display_name}."
  rescue ArgumentError => e
    redirect_to recharge_unmatched_path, alert: e.message
  end

  private

  def customer_id_from_params
    if params[:subscription_id].present?
      RechargeSubscription.find(params[:subscription_id]).customer_id
    elsif params[:issue_id].present?
      RechargeChargeIssue.find(params[:issue_id]).customer_id
    end
  end
end
