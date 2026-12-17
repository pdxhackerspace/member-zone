class CashPaymentsController < AuthenticatedController
  include Pagy::Method

  # Recording cash is its own privilege because it moves a member's dues status directly,
  # with no processor to reconcile against. Reading the ledger is not: a billing coordinator
  # reconciling a month needs every payment in it, cash included.
  before_action -> { require_any_privilege!(:'payments.view', :'payments.manage_cash') }, only: %i[index show]
  before_action -> { require_privilege!(:'payments.manage_cash') }, only: %i[new create edit update destroy]

  before_action :set_cash_payment, only: %i[show edit update destroy]

  def index
    all_payments = CashPayment.all

    # Cash has no processor to reconcile against, so the useful buckets are periods: what
    # came in this month, and what the year adds up to.
    @total_count = all_payments.count
    @month_count = all_payments.paid_between(Date.current.beginning_of_month, Date.current.end_of_month).count
    @year_count = all_payments.paid_between(Date.current.beginning_of_year, Date.current.end_of_year).count

    @cash_payments = filtered_cash_payments(all_payments)
    @cash_payments = @cash_payments.search(params[:q]) if params[:q].present?

    @cash_payments = @cash_payments.includes(:user, :membership_plan, :recorded_by).ordered
    @payment_count = @cash_payments.count
    @total_amount = @cash_payments.sum(:amount)

    @filter_active = params[:period].present? || params[:q].present?

    @pagy, @cash_payments = pagy(@cash_payments, limit: 100)
  end

  def show; end

  def new
    @cash_payment = CashPayment.new(paid_on: Date.current)
    @cash_payment.user_id = params[:user_id] if params[:user_id].present?

    return if @cash_payment.user_id.blank?

    user = User.find(@cash_payment.user_id)
    personal_plans = user.personal_membership_plans
    @cash_payment.membership_plan_id = personal_plans.first&.id if personal_plans.one?
  end

  def edit; end

  def create
    @cash_payment = CashPayment.new(cash_payment_params)
    @cash_payment.recorded_by = current_user

    if @cash_payment.save
      CashPayments::Recorder.new(@cash_payment, actor: current_user).call
      redirect_to cash_payment_path(@cash_payment),
                  notice: "Cash payment recorded for #{@cash_payment.user.display_name}."
    else
      render :new, status: :unprocessable_content
    end
  end

  def update
    original_user = @cash_payment.user

    if @cash_payment.update(cash_payment_params)
      CashPayments::Recorder.sync_payment_event!(@cash_payment)
      recalculate_user_cash_dues!(original_user) if original_user != @cash_payment.user
      recalculate_user_cash_dues!(@cash_payment.user)
      redirect_to cash_payment_path(@cash_payment), notice: 'Cash payment updated.'
    else
      render :edit, status: :unprocessable_content
    end
  end

  def destroy
    user = @cash_payment.user
    user_name = user.display_name

    ActiveRecord::Base.transaction do
      @cash_payment.destroy!
      recalculate_user_cash_dues!(user)
    end

    redirect_to cash_payments_path, notice: "Cash payment for #{user_name} deleted."
  end

  private

  def filtered_cash_payments(scope)
    case params[:period]
    when 'month'
      scope.paid_between(Date.current.beginning_of_month, Date.current.end_of_month)
    when 'year'
      scope.paid_between(Date.current.beginning_of_year, Date.current.end_of_year)
    else
      scope
    end
  end

  def set_cash_payment
    @cash_payment = CashPayment.find(params[:id])
  end

  def cash_payment_params
    params.expect(cash_payment: %i[user_id membership_plan_id amount paid_on notes])
  end

  # Rebuild the due date from whatever payments remain. Each cash payment keeps its own
  # plan, so deleting one does not fall back to the member's plan while an older cash
  # payment still covers a longer stretch. A guest's date is an access end someone set;
  # editing the payment must not replace it or change state, but last_payment_date still
  # matters when no end date was set.
  def recalculate_user_cash_dues!(user)
    return sync_guest_cash_bookkeeping!(user) if user.guest_member?

    coverage = Membership::PaymentCoverage.new(user)
    paid_at = coverage.latest_revival_at
    if paid_at.blank?
      clear_dues_without_payments!(user)
      return
    end

    attrs = { last_payment_date: paid_at.to_date }
    attrs[:dues_due_at] = coverage.dues_due_at if coverage.dues_due_at && !payment_locked?(user)
    revived = user.record_payment!(paid_at: paid_at, **attrs)
    return if revived || payment_locked?(user) || user.cancelled_member?

    MembershipStateResolution::MAX_EXPIRY_HOPS.times { break unless user.expire_membership_state! }
  end

  def clear_dues_without_payments!(user)
    user.update!(last_payment_date: nil, dues_due_at: nil)
    return if payment_locked?(user) || user.cancelled_member?

    user.transition_to!('inactive_member')
  end

  # A normal save runs expiry resolution. A guest whose access end has already passed
  # would be stored as inactive just because the cash payment was edited.
  def sync_guest_cash_bookkeeping!(user)
    paid_on = Membership::PaymentCoverage.new(user).latest_paid_on
    user.update_columns(last_payment_date: paid_on, updated_at: Time.current)
  end

  def payment_locked?(user)
    user.membership_state.in?(MembershipPayments::PAYMENT_LOCKED_STATES)
  end
end
