module Recharge
  # Writes one subscription line and the product catalog row it belongs to.
  # Membership standing is left to the synchronizer and the webhook. A change that
  # could move add-on payment status reconciles the members on either side of a
  # relink, and nothing else.
  class SubscriptionStore
    WATCHED = %w[status external_product_id external_variant_id quantity user_id].freeze

    def self.upsert(sub, reconcile: true, touched_user_ids: nil)
      new(sub).upsert(reconcile: reconcile, touched_user_ids: touched_user_ids)
    end

    def initialize(sub)
      @sub = sub.to_h.symbolize_keys
    end

    def upsert(reconcile: true, touched_user_ids: nil)
      return if recharge_id.blank?

      record = RechargeSubscription.find_or_initialize_by(recharge_id: recharge_id)
      previous_user_id = record.user_id if record.persisted?
      assign(record)
      changed = material_change?(record)
      record.save!
      attach_product(record)
      track_touched_users(touched_user_ids, previous_user_id, record.user_id)
      reconcile(previous_user_id, record.user_id) if changed && reconcile
      record
    end

    private

    def recharge_id
      @sub[:recharge_subscription_id].to_s.presence
    end

    def assign(record)
      record.assign_attributes(attributes)
      record.status = @sub[:status].to_s.upcase.presence
      record.user = resolve_user(record)
      record.last_synced_at = Time.current
    end

    def resolve_user(record)
      candidate = linked_user
      return candidate unless candidate.nil? && record.user_id.present?

      record.user
    end

    def attributes
      {
        customer_id: @sub[:customer_id].presence,
        product_title: @sub[:product_title],
        variant_title: @sub[:variant_title],
        sku: @sub[:sku],
        external_product_id: @sub[:external_product_id].presence,
        external_variant_id: @sub[:external_variant_id].presence,
        price: @sub[:price],
        quantity: quantity,
        next_charge_at: @sub[:next_charge_at],
        cancelled_at: @sub[:cancelled_at],
        raw_attributes: @sub[:raw_attributes].presence || {}
      }
    end

    def quantity
      value = @sub[:quantity].to_i
      value.positive? ? value : 1
    end

    def linked_user
      by_customer || by_email
    end

    def by_customer
      customer_id = @sub[:customer_id].presence
      return if customer_id.blank?

      User.find_by(recharge_customer_id: customer_id)
    end

    def by_email
      User.lookup_by_email(@sub[:email])
    end

    def material_change?(record)
      record.new_record? || WATCHED.any? { |attr| record.will_save_change_to_attribute?(attr) }
    end

    def attach_product(record)
      product = find_or_create_product(record)
      return if product.nil? || record.recharge_product_id == product.id

      record.update!(recharge_product: product)
    end

    def find_or_create_product(record)
      product_id = record.external_product_id.to_s
      variant_id = record.external_variant_id.to_s
      return if product_id.blank? && variant_id.blank?

      product = RechargeProduct.find_or_create_by!(external_product_id: product_id, external_variant_id: variant_id)
      refresh_product(product, record)
      product
    end

    def refresh_product(product, record)
      attrs = {
        product_title: record.product_title,
        variant_title: record.variant_title,
        sku: record.sku,
        last_seen_price: record.price
      }.compact
      product.update!(attrs) if attrs.any?
    end

    def track_touched_users(collection, previous_user_id, user_id)
      return if collection.nil?

      collection << previous_user_id
      collection << user_id
    end

    def reconcile(previous_user_id, user_id)
      User.where(id: [previous_user_id, user_id].compact.uniq).find_each do |user|
        AddOns::PaymentReconciler.call(user)
      end
    end
  end
end
