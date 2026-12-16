class RechargeProductsController < AuthenticatedController
  before_action -> { require_privilege!(:'add_ons.manage') }
  before_action :set_product, only: :update

  def index
    @products = RechargeProduct.ordered_for_review
    @subscriber_counts = RechargeSubscription.active.group(:recharge_product_id).distinct.count(:user_id)
    @add_on_plans = AddOnPlan.includes(:add_on, :membership_plan).sort_by { |plan| plan.add_on.name }
  end

  def update
    AddOns::ProductMapping.update(@product, mapping_params)
    AddOns::ReconcileProductSubscribersJob.perform_later(@product.id)
    redirect_to recharge_products_path, notice: 'Shopify product mapping saved.'
  end

  private

  def set_product
    @product = RechargeProduct.find(params[:id])
  end

  def mapping_params
    params.permit(:includes_membership, :ignored, entitlements: %i[add_on_plan_id quantity])
  end
end
