class UserAddOnsController < AuthenticatedController
  before_action -> { require_privilege!(:'add_ons.assign') }
  before_action :set_user_add_on, only: %i[edit update approve decline release recheck_payment]

  def index
    @directory = AddOns::Directory.new(params)
    @pagy, @user_add_ons = pagy(@directory.relation, limit: 50)
    @add_on_choices = AddOn.ordered
    load_payment_panels
  end

  def export
    directory = AddOns::Directory.new(params)
    send_data AddOns::CsvExport.generate(directory.relation),
              filename: "add-ons-#{Date.current.iso8601}.csv",
              type: 'text/csv'
  end

  def new
    @member = User.find(params[:user_id])
    prepare_form(@member, AddOn.find_by(id: params[:add_on_id]))
  end

  def edit; end

  def create
    member = User.find(params[:user_id])
    add_on = AddOn.find(request_fields[:add_on_id])
    @user_add_on = AddOns::Request.call(user: member, add_on: add_on, by: current_user,
                                        **AddOns::Choice.from(request_fields))
    if @user_add_on.persisted?
      redirect_to user_path(member), notice: 'Add-on assigned.'
    else
      prepare_form(member, add_on)
      render :new, status: :unprocessable_content
    end
  end

  def update
    result = AddOns::Update.call(@user_add_on, update_fields, by: current_user)
    if result.errors.empty?
      redirect_to user_path(@user_add_on.user), notice: 'Add-on updated.'
    else
      render :edit, status: :unprocessable_content
    end
  end

  def approve
    finish(AddOns::Approve.call(@user_add_on, by: current_user), 'Add-on approved.')
  end

  def decline
    finish(AddOns::Decline.call(@user_add_on, by: current_user), 'Add-on declined.')
  end

  def release
    finish(AddOns::Release.call(@user_add_on, by: current_user), 'Add-on ended.')
  end

  def recheck_payment
    AddOns::PaymentReconciler.call(@user_add_on.user)
    redirect_back_or_to user_add_ons_path, notice: 'Payment rechecked.'
  end

  private

  def finish(record, notice)
    if record.errors.empty?
      redirect_back_or_to user_add_ons_path, notice: notice
    else
      redirect_back_or_to user_add_ons_path, alert: record.errors.full_messages.to_sentence
    end
  end

  def set_user_add_on
    @user_add_on = UserAddOn.find(params[:id])
  end

  def load_payment_panels
    @unclaimed_payers = User.where('unclaimed_add_on_payments_count > 0').order(:full_name).limit(50)
    @unlinked_subscriptions = RechargeSubscription.unlinked.ordered.limit(50)
  end

  def prepare_form(member, add_on)
    @member = member
    @add_on = add_on
    @add_ons = AddOn.ordered
    @user_add_on = member.user_add_ons.new(add_on: add_on) if @user_add_on.nil?
  end

  def request_fields
    params.expect(user_add_on: %i[add_on_id membership_plan_id add_on_unit_id identifier notes complimentary])
  end

  def update_fields
    raw = params.expect(user_add_on: %i[membership_plan_id add_on_unit_id identifier notes complimentary])
    raw[:complimentary] = ActiveModel::Type::Boolean.new.cast(raw[:complimentary]).present?
    raw[:membership_plan_id] = raw[:complimentary] ? nil : raw[:membership_plan_id].presence
    raw[:add_on_unit_id] = raw[:add_on_unit_id].presence
    raw
  end
end
