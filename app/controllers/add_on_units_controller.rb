class AddOnUnitsController < AuthenticatedController
  before_action -> { require_privilege!(:'add_ons.manage') }
  before_action :set_add_on

  def create
    if AddOns::UnitRange.call(@add_on, params[:labels])
      redirect_to edit_add_on_path(@add_on), notice: 'Units added.'
    else
      redirect_to edit_add_on_path(@add_on), alert: @add_on.errors.full_messages.to_sentence
    end
  end

  def update
    unit = @add_on.add_on_units.find(params[:id])
    unit.update!(active: ActiveModel::Type::Boolean.new.cast(unit_params[:active]))
    notice = unit.active? ? 'Unit activated.' : 'Unit deactivated.'
    redirect_to edit_add_on_path(@add_on), notice: notice
  end

  private

  def set_add_on
    @add_on = AddOn.find(params[:add_on_id])
  end

  def unit_params
    params.expect(add_on_unit: [:active])
  end
end
