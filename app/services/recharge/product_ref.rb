module Recharge
  # Shopify product and variant ids, from either Recharge API shape.
  #
  # 2021-01 sends shopify_product_id and shopify_variant_id.
  # 2021-11 sends external_product_id.ecommerce and external_variant_id.ecommerce.
  # Charge line items use the same keys. A blank id stays blank; nothing here guesses
  # from the price.
  module ProductRef
    module_function

    def extract(payload)
      hash = stringify(payload)
      {
        external_product_id: id_from(hash, 'external_product_id', 'shopify_product_id'),
        external_variant_id: id_from(hash, 'external_variant_id', 'shopify_variant_id')
      }
    end

    def stringify(payload)
      hash = payload.respond_to?(:to_h) ? payload.to_h : {}
      hash.deep_stringify_keys
    end

    def id_from(hash, nested_key, scalar_key)
      nested = hash[nested_key]
      from_nested = nested.is_a?(Hash) ? nested['ecommerce'] : nil
      clean(from_nested.presence || hash[scalar_key])
    end

    def clean(value)
      value.to_s.strip.presence
    end
  end
end
