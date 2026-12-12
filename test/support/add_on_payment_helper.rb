module AddOnPaymentHelper
  def map_shelf(product_id: "prod-#{SecureRandom.hex(3)}", variant_id: "var-#{SecureRandom.hex(3)}",
                quantity: 1, ignored: false, includes_membership: false)
    product = RechargeProduct.create!(
      external_product_id: product_id, external_variant_id: variant_id,
      product_title: 'Shelf', variant_title: 'Monthly', sku: 'SHELF', last_seen_price: 25,
      includes_membership: includes_membership, ignored: ignored
    )
    unless ignored
      RechargeProductEntitlement.create!(
        recharge_product: product, add_on_plan: add_on_plans(:shelf_storage), quantity: quantity
      )
    end
    product
  end

  def subscribe(user, product, status: 'ACTIVE', quantity: 1, **options)
    RechargeSubscription.create!(
      recharge_id: options[:recharge_id] || "sub-#{SecureRandom.hex(4)}",
      user: user, recharge_product: product, customer_id: options[:customer_id],
      status: status, product_title: product.product_title, variant_title: product.variant_title,
      sku: product.sku, external_product_id: product.external_product_id.presence,
      external_variant_id: product.external_variant_id.presence,
      price: options.fetch(:price, 25), quantity: quantity, raw_attributes: {}
    )
  end

  def hold_shelf(user, created_at: Time.current, status: 'active', payment_status: 'not_tracked')
    UserAddOn.create!(
      user: user, add_on: add_ons(:shelf), membership_plan: membership_plans(:supplementary_storage),
      status: status, payment_status: payment_status, started_on: Date.current, created_at: created_at
    )
  end

  def lapsed_template
    EmailTemplate.create!(
      key: 'add_on_payment_lapsed', name: 'Add-on Payment Stopped',
      subject: 'Payment stopped for {{add_on_name}}',
      body_html: '<p>{{add_on_name}}</p>', body_text: '{{add_on_name}}',
      enabled: true, send_immediately: true
    )
  end
end
