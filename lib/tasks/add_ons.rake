namespace :add_ons do
  desc 'Reconcile Shopify subscription coverage onto member add-ons'
  task reconcile_payments: :environment do
    puts AddOns::PaymentReconcileRunner.call(dry_run: false).join("\n")
  end

  desc 'Print add-on payment reconciliation changes without writing them'
  task reconcile_payments_preview: :environment do
    puts AddOns::PaymentReconcileRunner.call(dry_run: true).join("\n")
  end
end
