module AddOns
  # Saves what one Shopify product pays for. Ignore drops entitlements and membership.
  # The caller queues reconciliation for members subscribed to the product.
  class ProductMapping
    def self.update(product, params)
      new(product, params).update
    end

    def initialize(product, params)
      @product = product
      @params = params
    end

    def update
      RechargeProduct.transaction do
        @product.update!(flags)
        replace_entitlements
      end
      @product
    end

    private

    def flags
      ignored = truthy(@params[:ignored])
      {
        ignored: ignored,
        includes_membership: ignored ? false : truthy(@params[:includes_membership]),
        reviewed_at: Time.current
      }
    end

    def replace_entitlements
      @product.entitlements.destroy_all
      return if @product.ignored?

      entitlements_by_plan.each do |plan_id, quantity|
        @product.entitlements.create!(add_on_plan_id: plan_id, quantity: quantity)
      end
    end

    def entitlements_by_plan
      rows.each_with_object(Hash.new(0)) do |row, counts|
        counts[row[:add_on_plan_id]] += quantity(row)
      end
    end

    def rows
      entitlement_rows.filter_map do |row|
        row = row.to_h.symbolize_keys
        row[:add_on_plan_id].present? ? row : nil
      end
    end

    # The form posts entitlements as a hash keyed by row index. A caller may also pass an array.
    def entitlement_rows
      values = @params[:entitlements]
      return [] if values.blank?
      return values.values if values.respond_to?(:values) && !values.is_a?(Array)

      Array(values)
    end

    def quantity(row)
      value = row[:quantity].to_i
      value.positive? ? value : 1
    end

    def truthy(value)
      ActiveModel::Type::Boolean.new.cast(value) == true
    end
  end
end
