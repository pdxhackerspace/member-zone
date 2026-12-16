class MemberAddOnsController < AuthenticatedController
  before_action :set_own_add_on, only: %i[show release]

  def show; end

  def new
    @add_ons = AddOn.visible.ordered
    @add_on = @add_ons.find_by(id: params[:add_on_id])
    @user_add_on = current_user.user_add_ons.new(add_on: @add_on)
  end

  def create
    add_on = AddOn.visible.find(member_fields[:add_on_id])
    @user_add_on = AddOns::Request.call(
      user: current_user, add_on: add_on, by: current_user, **AddOns::Choice.from(member_fields)
    )
    if @user_add_on.persisted?
      redirect_to member_add_on_path(@user_add_on)
    else
      @add_ons = AddOn.visible.ordered
      @add_on = add_on
      render :new, status: :unprocessable_content
    end
  end

  def release
    cancelling = @user_add_on.pending?
    result = AddOns::Release.call(@user_add_on, by: current_user)
    if result.errors.empty?
      redirect_to user_path(current_user), notice: cancelling ? 'Request cancelled.' : 'Add-on ended.'
    else
      redirect_to user_path(current_user), alert: result.errors.full_messages.to_sentence
    end
  end

  private

  def set_own_add_on
    @user_add_on = current_user.user_add_ons.find(params[:id])
  end

  def member_fields
    params.expect(user_add_on: %i[add_on_id membership_plan_id add_on_unit_id identifier])
  end
end
