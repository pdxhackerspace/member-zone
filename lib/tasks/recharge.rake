namespace :recharge do
  desc 'Backfill historical subscription events from Recharge API into PaymentEvents. ' \
       'Only creates events — does not change membership status. ' \
       'Usage: rake recharge:backfill_subscriptions[365] (days to look back, default 1825 / ~5 years)'
  task :backfill_subscriptions, [:days] => :environment do |_t, args|
    days = (args[:days] || 1825).to_i
    lookback = days.days

    puts "Fetching subscription history from Recharge (#{days} days back)..."
    puts "This is history-only mode: creating PaymentEvents without changing membership status.\n\n"

    sync = Recharge::SubscriptionSynchronizer.new(lookback: lookback, history_only: true)
    stats = sync.call

    puts "\nDone!"
    puts "  #{stats[:created]} subscription_started events created"
    puts "  #{stats[:cancelled]} subscription_cancelled events created"
    puts "  #{stats[:skipped]} skipped (already existed or no matching user)"
  end

  desc 'Pull every Recharge subscription and store it. Does not change membership standing. ' \
       'The older backfill_subscriptions task records payment events inside a lookback window.'
  task import_subscriptions: :environment do
    subscriptions = Recharge::Client.new.all_subscriptions
    touched_user_ids = Set.new
    puts "Storing #{subscriptions.size} subscriptions..."
    subscriptions.each do |sub|
      Recharge::SubscriptionStore.upsert(sub, reconcile: false, touched_user_ids: touched_user_ids)
    end
    touched_user_ids.compact.uniq.each { |user_id| AddOns::PaymentReconciler.call(User.find(user_id)) }
    puts 'Done.'
  end

  desc 'Run subscription sync with a custom lookback. ' \
       'Unlike backfill, this DOES update membership status. ' \
       'Usage: rake recharge:subscription_sync[30] (days to look back, default 2 / 48 hours)'
  task :subscription_sync, [:days] => :environment do |_t, args|
    days = (args[:days] || 2).to_i
    lookback = days.days

    puts "Running subscription sync (#{days} days back)..."

    sync = Recharge::SubscriptionSynchronizer.new(lookback: lookback)
    stats = sync.call

    puts "\nDone!"
    puts "  #{stats[:created]} activated"
    puts "  #{stats[:cancelled]} cancelled"
    puts "  #{stats[:skipped]} skipped"
  end

  desc 'Read-only audit of members whose standing rests on Recharge. Does not move anyone.'
  task audit: :environment do
    findings = Recharge::StandingAudit.call
    print_audit(findings)
  end

  desc 'Preview the Recharge standing audit. Same read-only findings as recharge:audit.'
  task audit_preview: :environment do
    findings = Recharge::StandingAudit.call
    print_audit(findings)
  end

  def print_audit(findings)
    puts "#{findings.size} finding(s)"
    findings.each do |finding|
      who = finding.user&.display_name || 'unmatched'
      puts "  #{finding.kind}: #{who} #{finding.evidence.inspect}"
    end
  end
end
