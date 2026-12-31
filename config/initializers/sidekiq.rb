require 'sidekiq'
require 'sidekiq-cron'

redis_url = ENV.fetch('REDIS_URL', 'redis://redis:6379/0')

Sidekiq.configure_server do |config|
  config.redis = { url: redis_url }

  # Plain queue names — no prefix needed since this app has its own Redis instance.
  # Do NOT use ActiveJob queue_name_prefix; it double-prefixes with sidekiq-cron.
  config.queues = %w[default mailers]

  # Schedule recurring jobs (only runs in Sidekiq server process)
  # Note: When using active_job: true, don't specify a prefixed queue name -
  # ActiveJob will apply its own prefix automatically

  # PayPal Payment Sync - Daily at 6am
  Sidekiq::Cron::Job.create(
    name: 'PayPal Payment Sync - Daily at 6am',
    cron: '0 6 * * *',
    class: 'Paypal::PaymentSyncJob',
    active_job: true
  )

  # Recharge Payment Sync - Every 6 hours (safety net for missed charge webhooks)
  Sidekiq::Cron::Job.find('Recharge Payment Sync - Daily at 6am')&.destroy
  Sidekiq::Cron::Job.create(
    name: 'Recharge Payment Sync - Every 6 hours',
    cron: '15 */6 * * *',
    class: 'Recharge::PaymentSyncJob',
    active_job: true
  )

  # Recharge Subscription Sync - Every 6 hours (safety net for missed webhooks)
  Sidekiq::Cron::Job.create(
    name: 'Recharge Subscription Sync - Every 6 hours',
    cron: '0 */6 * * *',
    class: 'Recharge::SubscriptionSyncJob',
    active_job: true
  )

  # Recharge webhook registration check - Daily at 5:15am
  Sidekiq::Cron::Job.create(
    name: 'Recharge Webhook Health - Daily at 5:15am',
    cron: '15 5 * * *',
    class: 'Recharge::WebhookHealthJob',
    active_job: true
  )

  # Full subscription read so last_synced_at is meaningful for every stored row
  Sidekiq::Cron::Job.create(
    name: 'Recharge Subscription Full Sync - Weekly Sunday 5am',
    cron: '0 5 * * 0',
    class: 'Recharge::SubscriptionFullSyncJob',
    active_job: true
  )

  # Read-only standing audit after the morning syncs
  Sidekiq::Cron::Job.create(
    name: 'Recharge Standing Audit - Daily at 6:30am',
    cron: '30 6 * * *',
    class: 'Recharge::StandingAuditJob',
    active_job: true
  )

  # Access Controller Ping - Every 10 minutes
  Sidekiq::Cron::Job.create(
    name: 'Access Controller Ping - Every 10 minutes',
    cron: '*/10 * * * *',
    class: 'AccessControllerPingJob',
    active_job: true
  )

  # AI / Ollama health - Every 10 minutes
  Sidekiq::Cron::Job.create(
    name: 'AI Ollama Health Check - Every 10 minutes',
    cron: '*/10 * * * *',
    class: 'AiOllamaHealthCheckJob',
    active_job: true
  )

  # Printer health - Every 10 minutes
  Sidekiq::Cron::Job.create(
    name: 'Printer Health Check - Every 10 minutes',
    cron: '*/10 * * * *',
    class: 'PrinterHealthCheckJob',
    active_job: true
  )

  # Access Controller Backup - Daily at 1am
  Sidekiq::Cron::Job.create(
    name: 'Access Controller Backup - Daily at 1am',
    cron: '0 1 * * *',
    class: 'AccessControllerBackupJob',
    active_job: true
  )

  # Training link content - Daily at 3:40am, before the morning digest, so a page that
  # changed yesterday is in the change log by the time the digest decides to send.
  Sidekiq::Cron::Job.create(
    name: 'Training Link Content Check - Daily at 3:40am',
    cron: '40 3 * * *',
    class: 'TrainingResources::LinkContentCheckJob',
    active_job: true
  )

  # Membership State Tick - Daily at 4am, before the payment syncs and reminders so
  # they see today's states rather than yesterday's.
  Sidekiq::Cron::Job.create(
    name: 'Membership State Tick - Daily at 4am',
    cron: '0 4 * * *',
    class: 'Membership::TickJob',
    active_job: true
  )

  # Parking Notice Expiration - Daily at 7am
  Sidekiq::Cron::Job.create(
    name: 'Parking Notice Expiration - Daily at 7am',
    cron: '0 7 * * *',
    class: 'ParkingNoticeExpirationJob',
    active_job: true
  )

  # Slack Signup Reminder - Daily at 7am
  Sidekiq::Cron::Job.create(
    name: 'Slack Signup Reminder - Daily at 7am',
    cron: '0 7 * * *',
    class: 'SlackSignupReminderJob',
    active_job: true
  )

  # Application Link Reminder - Daily at 7:15am
  Sidekiq::Cron::Job.create(
    name: 'Application Link Reminder - Daily at 7:15am',
    cron: '15 7 * * *',
    class: 'ApplicationLinkReminderJob',
    active_job: true
  )

  # Overdue Payment Reminder - Daily at 7:30am (cadence enforced per member)
  Sidekiq::Cron::Job.create(
    name: 'Overdue Payment Reminder - Daily at 7:30am',
    cron: '30 7 * * *',
    class: 'PaymentOverdueReminderJob',
    active_job: true
  )

  # Orientation Reminder - Daily at 7:45am (cadence enforced per member)
  Sidekiq::Cron::Job.create(
    name: 'Orientation Reminder - Daily at 7:45am',
    cron: '45 7 * * *',
    class: 'OrientationReminderJob',
    active_job: true
  )

  # Lapsed Member Access Reminder - Daily at 8:05am
  Sidekiq::Cron::Job.create(
    name: 'Lapsed Member Access Reminder - Daily at 8:05am',
    cron: '5 8 * * *',
    class: 'LapsedAccessReminderJob',
    active_job: true
  )

  # Blank Parking Permit Details Reminder - Daily at 8:10am (cadence enforced per permit)
  Sidekiq::Cron::Job.create(
    name: 'Blank Parking Permit Details Reminder - Daily at 8:10am',
    cron: '10 8 * * *',
    class: 'ParkingPermitDetailsReminderJob',
    active_job: true
  )

  # API Token Expiry Reminder - Daily at 8:15am (cadence enforced per token)
  Sidekiq::Cron::Job.create(
    name: 'API Token Expiry Reminder - Daily at 8:15am',
    cron: '15 8 * * *',
    class: 'ApiTokenExpiryReminderJob',
    active_job: true
  )

  # Training Resource Digest - Daily at 8:20am (at most once per the configured interval)
  Sidekiq::Cron::Job.create(
    name: 'Training Resource Digest - Daily at 8:20am',
    cron: '20 8 * * *',
    class: 'TrainingResources::UpdateDigestJob',
    active_job: true
  )

  # Training Request Reminder - Daily at 8:25am (cadence enforced per request)
  Sidekiq::Cron::Job.create(
    name: 'Training Request Reminder - Daily at 8:25am',
    cron: '25 8 * * *',
    class: 'TrainingRequestReminderJob',
    active_job: true
  )

  # Login Link Expiration - Daily at 8am
  Sidekiq::Cron::Job.create(
    name: 'Login Link Expiration - Daily at 8am',
    cron: '0 8 * * *',
    class: 'LoginLinkExpirationJob',
    active_job: true
  )

  # Membership Application Reminders - Daily at 9am
  Sidekiq::Cron::Job.create(
    name: 'Membership Application Reminders - Daily at 9am',
    cron: '0 9 * * *',
    class: 'MembershipApplicationReminderJob',
    active_job: true
  )

  # Admin Dashboard Urgent Digest - Daily at 9:15am, after morning reminders so queued mail
  # is included in mailer health checks and admins see the day's reminder backlog.
  Sidekiq::Cron::Job.find('Admin Dashboard Urgent Digest - Daily at 7am')&.destroy
  Sidekiq::Cron::Job.create(
    name: 'Admin Dashboard Urgent Digest - Daily at 9:15am',
    cron: '15 9 * * *',
    class: 'AdminDashboardUrgentDigestJob',
    active_job: true
  )

  # Membership Application AI Feedback Retry - Every 30 minutes
  Sidekiq::Cron::Job.create(
    name: 'Membership Application AI Feedback Retry - Every 30 minutes',
    cron: '*/30 * * * *',
    class: 'MembershipApplicationAiFeedbackRetryJob',
    active_job: true
  )

  # Message Trash Cleanup - Daily at 5am
  Sidekiq::Cron::Job.create(
    name: 'Message Trash Cleanup - Daily at 5am',
    cron: '0 5 * * *',
    class: 'MessageTrashCleanupJob',
    active_job: true
  )

  # Queued Mail Retry Sweep - Every 5 minutes. Picks up messages that could not be sent when they
  # were raised, so an SMTP outage delays mail instead of losing it.
  Sidekiq::Cron::Job.create(
    name: 'Queued Mail Retry Sweep - Every 5 minutes',
    cron: '*/5 * * * *',
    class: 'QueuedMailRetrySweepJob',
    active_job: true
  )

  # Audit Logs - a little past every hour, queueing a run for each source whose interval has elapsed
  Sidekiq::Cron::Job.create(
    name: 'Audit Log Dispatch - Hourly',
    cron: '2 * * * *',
    class: 'AuditLogs::DispatchJob',
    active_job: true
  )

  # Credentials - provider health every ten minutes; expiry and reconciliation after
  # Membership::TickJob has settled member standing at 4 AM.
  Sidekiq::Cron::Job.create(
    name: 'Credential Provider Health - Every 10 minutes',
    cron: '*/10 * * * *',
    class: 'Credentials::HealthCheckJob',
    active_job: true
  )
  Sidekiq::Cron::Job.create(
    name: 'Credential Expiry - Daily at 4:20am',
    cron: '20 4 * * *',
    class: 'Credentials::ExpireJob',
    active_job: true
  )
  Sidekiq::Cron::Job.create(
    name: 'Credential Reconcile - Daily at 4:30am',
    cron: '30 4 * * *',
    class: 'Credentials::ReconcileJob',
    active_job: true
  )

  # Member Geocoding - Hourly
  Sidekiq::Cron::Job.create(
    name: 'Member Geocoding - Hourly',
    cron: '0 * * * *',
    class: 'MemberGeocodingJob',
    active_job: true
  )

  # Add-on payments. Reconcile after membership standing has settled, then remind
  # once the morning mail window is open.
  Sidekiq::Cron::Job.create(
    name: 'Add-on Payment Reconcile - Daily at 4:40am',
    cron: '40 4 * * *',
    class: 'AddOns::PaymentReconcileJob',
    active_job: true
  )
  Sidekiq::Cron::Job.create(
    name: 'Add-on Unpaid Reminder - Daily at 7:35am',
    cron: '35 7 * * *',
    class: 'AddOns::UnpaidReminderJob',
    active_job: true
  )
end

Sidekiq.configure_client do |config|
  config.redis = { url: redis_url }
end
