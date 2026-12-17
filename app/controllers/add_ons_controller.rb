class AddOnsController < AuthenticatedController
  before_action -> { require_privilege!(:'add_ons.manage') }
  before_action :set_add_on, only: %i[edit update destroy]
  before_action :load_form_lists, only: %i[index edit create update]

  def index
    load_catalog
    @add_on = AddOn.new
  end

  def edit
    @units = @add_on.add_on_units.ordered
  end

  def create
    @add_on = AddOn.new(add_on_params)
    if @add_on.save
      redirect_to edit_add_on_path(@add_on), notice: 'Add-on created.'
    else
      load_catalog
      render :index, status: :unprocessable_content
    end
  end

  def update
    previous_group_ids = @add_on.complimentary_group_ids
    if @add_on.update(add_on_params)
      @add_on.reload
      group_ids = previous_group_ids | @add_on.complimentary_group_ids
      AddOns::ComplimentarySync.add_on(@add_on, group_ids: group_ids)
      redirect_to edit_add_on_path(@add_on), notice: 'Add-on updated.'
    else
      @units = @add_on.add_on_units.ordered
      render :edit, status: :unprocessable_content
    end
  end

  def destroy
    if @add_on.destroy
      redirect_to add_ons_path, notice: 'Add-on deleted.'
    else
      redirect_to edit_add_on_path(@add_on), alert: @add_on.errors.full_messages.to_sentence
    end
  end

  private

  def set_add_on
    @add_on = AddOn.find(params[:id])
  end

  def load_catalog
    @add_ons = AddOn.ordered
    @holder_counts = UserAddOn.holding.group(:add_on_id).count
    @unit_totals = AddOnUnit.active.group(:add_on_id).count
    @unit_used = UserAddOn.holding.where.not(add_on_unit_id: nil).group(:add_on_id).count
  end

  def load_form_lists
    @plans = MembershipPlan.supplementary.shared.ordered
    @categories = AddOn.distinct.order(:category).pluck(:category)
    @complimentary_groups = ApplicationGroup.includes(:application).ordered_by_name
  end

  def add_on_params
    params.expect(add_on: [:name, :description, :category, :approval_mode, :identifier_mode,
                           :identifier_label, :identifier_example, :visible, :cost_mode, :display_order,
                           { membership_plan_ids: [], complimentary_group_ids: [] }])
  end
end
