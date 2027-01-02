class User < ApplicationRecord
  include SensitiveFields
  include MembershipState
  include BuildingAccessTraining
  include CredentialLifecycle

  encrypts_sensitive_string :email, :mailing_address, :phone_number
  encrypts_sensitive_string_array :extra_emails
  has_email_lookup :email, digest_column: :email_lookup_digest

  belongs_to :membership_plan, optional: true # Primary plan
  has_many :user_supplementary_plans, dependent: :destroy
  has_many :supplementary_plans, through: :user_supplementary_plans, source: :membership_plan
  has_many :user_add_ons, dependent: :restrict_with_error
  has_many :approved_user_add_ons, class_name: 'UserAddOn', foreign_key: :approved_by_id,
                                   dependent: :nullify, inverse_of: :approved_by
  has_one :sheet_entry, dependent: :nullify
  has_one :slack_user, dependent: :nullify
  has_one :authentik_user, dependent: :nullify
  # Before personal plans: a plan refuses to go while it still has cash payments.
  has_many :cash_payments, dependent: :destroy
  has_many :personal_membership_plans, class_name: 'MembershipPlan', dependent: :destroy
  has_many :paypal_payments, dependent: :nullify
  has_many :recharge_payments, dependent: :nullify
  has_many :recharge_subscriptions, dependent: :nullify
  has_many :recharge_charge_issues, dependent: :nullify
  has_many :payment_events, dependent: :destroy
  has_many :journals, dependent: :destroy
  has_many :access_logs, dependent: :nullify
  has_many :announcer_subscriptions, dependent: :destroy
  has_many :announcers, through: :announcer_subscriptions
  has_many :announcer_runs, dependent: :delete_all
  has_many :rfids, dependent: :destroy
  has_many :trainer_capabilities, dependent: :destroy
  has_many :training_topics, through: :trainer_capabilities
  has_many :training_requests, dependent: :destroy
  has_many :training_requests_responded, class_name: 'TrainingRequest', foreign_key: :responded_by_id,
                                         dependent: :nullify, inverse_of: :responded_by
  has_many :user_links,     dependent: :destroy
  has_many :user_interests, dependent: :destroy
  has_many :interests,      through: :user_interests
  has_many :trainings_as_trainee, class_name: 'Training', foreign_key: 'trainee_id', dependent: :destroy
  has_many :training_agreement_acknowledgements, dependent: :destroy
  has_many :trainings_as_trainer, class_name: 'Training', foreign_key: 'trainer_id', dependent: :destroy
  has_and_belongs_to_many :application_groups
  has_many :queued_mails, foreign_key: 'recipient_id', dependent: :nullify
  has_many :notification_opt_outs, dependent: :destroy
  has_many :reported_incidents, class_name: 'IncidentReport', foreign_key: 'reporter_id', dependent: :nullify
  has_and_belongs_to_many :incident_reports, join_table: 'incident_report_members'
  has_many :parking_notice_members, dependent: :destroy
  has_many :parking_notices, through: :parking_notice_members
  has_many :parking_permit_links, dependent: :delete_all
  has_many :api_tokens, dependent: :destroy
  has_many :membership_applications, -> { newest_first }, dependent: :nullify, inverse_of: :user
  has_many :invitations, dependent: :nullify
  has_many :sent_invitations, class_name: 'Invitation', foreign_key: 'invited_by_id', dependent: :nullify
  has_many :sent_messages, class_name: 'Message', foreign_key: 'sender_id', dependent: :destroy
  has_many :received_messages, class_name: 'Message', foreign_key: 'recipient_id', dependent: :destroy
  validates :authentik_id, uniqueness: true, allow_blank: true
  validates :username, uniqueness: true, allow_blank: true
  validates :email,
            allow_blank: true,
            format: {
              with: URI::MailTo::EMAIL_REGEXP,
              allow_blank: true
            }
  validates :email_lookup_digest, uniqueness: true, allow_blank: true
  validates :payment_type, inclusion: { in: %w[unknown sponsored paypal recharge kofi cash inactive] }

  generates_token_for :notification_preferences, expires_in: 1.year do
    email
  end

  # A past-due reminder's "I've cancelled" link. It dies on its own, and a payment
  # recorded on or after the last paid-on date invalidates it, so the link cannot
  # cancel someone who has since paid. The date alone is not enough: a payment on
  # that same day does not move last_payment_on. Linking an older charge also attaches
  # its siblings. One of those on or after the last paid-on date retires the link too.
  MEMBERSHIP_CANCELLATION_LINK_TTL = 30.days
  generates_token_for :membership_cancellation, expires_in: MEMBERSHIP_CANCELLATION_LINK_TTL do
    [
      last_payment_on,
      cancellation_link_sequence,
      cash_payments.maximum(:id),
      id && KofiPayment.where(user_id: id).maximum(:id)
    ].join(':')
  end

  PROFILE_VISIBILITY_OPTIONS = %w[public members private].freeze

  # The settings by which a member has opted into being shown to other members. 'private'
  # is the absent one: those profiles are for their owner and for the roles entitled to
  # read any profile.
  SHARED_PROFILE_VISIBILITIES = %w[public members].freeze

  # Lookup digests are derived from email and carry no meaning in a member's history.
  JOURNAL_DERIVED_ATTRIBUTES = %w[email_lookup_digest extra_email_lookup_digests].freeze
  validates :profile_visibility, inclusion: { in: PROFILE_VISIBILITY_OPTIONS }
  validates :dues_status, inclusion: { in: %w[current lapsed inactive unknown] }
  validates :mailing_latitude,
            numericality: { greater_than_or_equal_to: -90, less_than_or_equal_to: 90 },
            allow_nil: true
  validates :mailing_longitude,
            numericality: { greater_than_or_equal_to: -180, less_than_or_equal_to: 180 },
            allow_nil: true
  validate :extra_emails_format
  validate :email_is_unique

  # Submitted with admin user form: if set for guest/sponsored, sets dues_due_at to now + N months
  attr_accessor :sponsored_guest_duration_months

  # Virtual attribute for comma-separated alias editing
  def aliases_text
    (aliases || []).join(', ')
  end

  def aliases_text=(value)
    self.aliases = value.to_s.split(',').map(&:strip).compact_blank.uniq
  end

  def self.lookup_by_email(email)
    by_email(email).first
  end

  def self.by_email(email)
    digest = SensitiveData.email_digest(email)
    normalized = SensitiveData.normalize_email(email)
    return none if digest.blank?

    where(email_lookup_digest: digest).or(where('LOWER(email) = ?', normalized))
  end

  def self.by_any_email(email)
    digest = SensitiveData.email_digest(email)
    normalized = SensitiveData.normalize_email(email)
    return none if digest.blank?

    where(email_lookup_digest: digest)
      .or(where('? = ANY(extra_email_lookup_digests)', digest))
      .or(where('LOWER(email) = ?', normalized))
      .or(where('EXISTS (SELECT 1 FROM unnest(extra_emails) AS email WHERE LOWER(email) = ?)', normalized))
  end

  def set_extra_email_lookup_digests
    return unless has_attribute?(:extra_email_lookup_digests)

    self.extra_email_lookup_digests = SensitiveData.email_digests(extra_emails)
  end

  def email_is_unique
    return if email.blank?

    relation = self.class.by_email(email)
    relation = relation.where.not(id: id) if persisted?
    errors.add(:email, :taken) if relation.exists?
  end

  # The member picker's search: a substring of name, username, or alias, or a whole email address.
  # Email is encrypted, so it cannot be matched by substring like the other fields; a whole
  # address still resolves through the lookup digest.
  scope :search_for_picker, lambda { |query|
    pattern = "%#{sanitize_sql_like(query.to_s.strip.downcase)}%"
    where(
      "LOWER(COALESCE(full_name, '')) LIKE :p " \
      "OR LOWER(COALESCE(username, '')) LIKE :p " \
      'OR EXISTS (SELECT 1 FROM unnest(aliases) AS a WHERE LOWER(a) LIKE :p)',
      p: pattern
    ).or(by_any_email(query.to_s.strip))
  }

  # Find a user whose full_name or any alias exactly matches the given name (case-insensitive).
  # No prefix or partial matching — the whole stored name must equal the query string.
  scope :by_name_or_alias, lambda { |name|
    normalized = name.to_s.strip.downcase
    where(
      'LOWER(full_name) = :name OR EXISTS ' \
      '(SELECT 1 FROM unnest(aliases) AS a WHERE LOWER(a) = :name)',
      name: normalized
    )
  }

  # The members a viewer who is not entitled to read every profile may be shown: the ones
  # who opted into sharing, plus the viewer themselves, who is always allowed to find their
  # own name. `where(id: nil)` for a missing viewer matches nobody.
  scope :profile_visible_to, lambda { |viewer|
    where(profile_visibility: SHARED_PROFILE_VISIBILITIES).or(where(id: viewer))
  }

  scope :active, -> { where(active: true) }
  scope :key_access_paused, -> { where(key_access_paused: true) }
  scope :key_access_active, -> { where(key_access_paused: false) }
  scope :admin, -> { where(is_admin: true) }
  scope :service_accounts, -> { where(service_account: true) }
  scope :non_service_accounts, -> { where(service_account: false) }
  scope :legacy, -> { where(legacy: true) }
  scope :non_legacy, -> { where(legacy: false) }
  scope :is_sponsored, -> { where(is_sponsored: true) }
  scope :authentik_dirty, -> { where(authentik_dirty: true) }
  scope :with_attribute, ->(key, value) { where('authentik_attributes ->> ? = ?', key.to_s, value.to_s) }
  scope :ordered_by_display_name, lambda {
    order(
      Arel.sql("LOWER(COALESCE(NULLIF(full_name, ''), NULLIF(username, ''), authentik_id)) ASC"),
      :username,
      :authentik_id
    )
  }

  def display_name
    full_name.presence || email.presence || authentik_id
  end

  def membership_approved_at
    membership_applications.approved.maximum(:reviewed_at) || created_at
  end

  # Add a name as an alias if it differs from full_name and isn't already present.
  # Returns true if the alias was added, false otherwise.
  def add_alias(name)
    return false if name.blank?

    normalized = name.to_s.strip
    return false if normalized.blank?
    return false if full_name.present? && full_name.strip.downcase == normalized.downcase
    return false if (aliases || []).any? { |a| a.strip.downcase == normalized.downcase }

    self.aliases = (aliases || []) + [normalized]
    true
  end

  # Add alias and save immediately.
  def add_alias!(name)
    add_alias(name) && save!
  end

  # Pause this member's RFID key access without removing or deactivating their keys.
  # Paused members are omitted from the sync payload (see AccessControllerPayloadBuilder); a sync
  # is enqueued automatically so doors drop their keys.
  def pause_key_access!
    return false if key_access_paused?

    update!(key_access_paused: true, key_access_paused_at: Time.current)
  end

  def resume_key_access!
    return false unless key_access_paused?

    update!(key_access_paused: false, key_access_paused_at: nil)
  end

  def username
    self[:username].presence || (authentik_attributes || {})['username'].presence || authentik_id
  end

  # Username (and optional @slack handle) for parking permits/tickets — avoids exposing legal names or email.
  def parking_member_label
    handle = slack_handle.presence || slack_user&.username
    handle.present? ? "#{username} @#{handle}" : username.to_s
  end

  # Not while acting through an API token: a token does what its scopes say, so the
  # administrator shortcuts that models take (ParkingNotice#clearable_by?, say) must not apply.
  def admin?
    is_admin? && !acting_through_api_token?
  end

  # Does this member hold a privilege? Admins always do: is_admin is a permanent
  # superuser bypass so misconfigured roles can never lock administrators out.
  #
  # Global privileges apply once any held topic confers them. Topic-scoped privileges
  # apply only for the topic that conferred them, so callers must pass that topic.
  #
  # During an API request the token's holder is limited to the token's scopes wherever the
  # question is asked — controller, model, or service — so no check made deeper down can hand
  # a token more than it was given.
  def can?(privilege_key, topic: nil)
    return false if acting_through_api_token? && Current.api_token.scopes.exclude?(privilege_key.to_s)
    return true if is_admin?

    privilege_conferred?(privilege_key, topic: topic)
  end

  # True while this user is the holder of the API token authenticating the current request.
  def acting_through_api_token?
    token = Current.api_token
    token.present? && token.user_id == id
  end

  # The same question with the is_admin bypass left out: does a role this member actually
  # holds confer the privilege? Admins pass can? for everything, so this is the only way to
  # tell authority someone was given from authority they merely cannot be locked out of.
  # Callers use it where the difference matters — warning an admin before they exercise a
  # decision that belongs to a role holder, for one.
  def privilege_conferred?(privilege_key, topic: nil)
    key = privilege_key.to_s
    return true if global_privilege_keys.include?(key)
    return false if topic.nil?

    topic_scoped_privilege_keys(topic).include?(key)
  end

  def global_privilege_keys
    @global_privilege_keys ||=
      conferred_privileges.filter_map { |_topic_id, privilege| privilege.key if privilege.global? }.uniq
  end

  # Topic-scoped privileges apply for the topic that conferred them and for that topic's
  # direct children: taking on a topic makes you responsible for the subtopics nested under
  # it. Reach stops after one level, so a privilege never cascades down a whole tree.
  def topic_scoped_privilege_keys(topic)
    conferring_ids = privilege_conferring_topic_ids(topic)

    conferred_privileges.filter_map do |conferring_topic_id, privilege|
      privilege.key if privilege.topic_scoped? && conferring_ids.include?(conferring_topic_id)
    end.uniq
  end

  # Does this member hold a privilege for at least one topic? Use for entry points such as
  # navigation, where the specific topic is not known yet.
  def can_for_any_topic?(privilege_key)
    return true if is_admin?

    key = privilege_key.to_s
    return true if global_privilege_keys.include?(key)

    conferred_privileges.any? { |_topic_id, privilege| privilege.key == key }
  end

  # Topics for which this member holds a topic-scoped privilege, including the direct
  # subtopics those privileges reach into.
  def topics_with_privilege(privilege_key)
    return TrainingTopic.all if is_admin?

    key = privilege_key.to_s
    topic_ids = conferred_privileges.filter_map { |topic_id, privilege| topic_id if privilege.key == key }.uniq

    TrainingTopic.where(id: topic_ids).or(TrainingTopic.where(parent_id: topic_ids))
  end

  # No-escalation rule: conferring a topic hands over its privileges, so the actor must
  # already hold everything it would grant. Containment covers global privileges only —
  # requiring it for topic-scoped ones would stop a director from appointing a trainer
  # for equipment they do not curate themselves.
  def may_confer?(topic, member_sources:)
    return true if is_admin?

    topic.conferred_global_privilege_keys(member_sources: member_sources).all? { |key| can?(key) }
  end

  # Renaming or deleting a topic on the strength of a parent's role. Unlike the usual
  # one-level reach in can?, this deliberately never matches the topic that conferred it: a
  # role attached to a parent hands out authority over its subtopics, not over itself.
  def may_manage_subtopic?(topic)
    return true if can?(:'training.topics.manage')

    parent_id = topic.is_a?(TrainingTopic) ? topic.parent_id : TrainingTopic.where(id: topic.to_i).pick(:parent_id)
    return false if parent_id.nil?

    conferred_privileges.any? do |conferring_topic_id, privilege|
      conferring_topic_id == parent_id && privilege.key == 'training.subtopics.manage'
    end
  end

  # Topic-scoped privileges that each open a topic's edit page: whoever holds one of them for a
  # topic (or its parent) gets the page, limited there to the parts that privilege covers.
  TOPIC_PAGE_PRIVILEGES = %w[
    training.topics.manage_links
    training.documents.manage
    training.topics.edit_details
    training.subtopics.create
  ].freeze

  # May this member open the topic's edit page? Shared by TrainingTopicsController, which
  # guards the page, and the catalog, which links to it and shows the topics it leads to.
  def may_open_topic_page?(topic)
    return true if can?(:'training.topics.manage')

    TOPIC_PAGE_PRIVILEGES.any? { |key| can?(key, topic: topic) } || may_manage_subtopic?(topic)
  end

  # The topics may_open_topic_page? lets this member open, as one query for list pages.
  def topics_with_page_access
    return TrainingTopic.all if can?(:'training.topics.manage')

    page_ids = conferring_topic_ids_for(TOPIC_PAGE_PRIVILEGES)
    subtopic_parent_ids = conferring_topic_ids_for(['training.subtopics.manage'])

    TrainingTopic.where(id: page_ids).or(TrainingTopic.where(parent_id: page_ids + subtopic_parent_ids))
  end

  # Appointing or removing a trainer confers the topic's can_train roles, and the Training
  # record created alongside confers its trained_in roles, so containment covers both.
  #
  # training.grant_trainer reaches every topic. training.subtopics.grant_trainer is a
  # steward's version: it reaches only the subtopics under the topic that conferred it.
  def may_manage_trainer_capability?(topic)
    return false unless can?(:'training.grant_trainer') || may_appoint_subtopic_trainer?(topic)

    may_confer?(topic, member_sources: TrainingTopicRole::MEMBER_SOURCES)
  end

  # Like may_manage_subtopic?, this never matches the conferring topic itself: a steward
  # appoints trainers for the subtopics under their area, not for the area.
  def may_appoint_subtopic_trainer?(topic)
    parent_id = topic.is_a?(TrainingTopic) ? topic.parent_id : TrainingTopic.where(id: topic.to_i).pick(:parent_id)
    return false if parent_id.nil?

    conferred_privileges.any? do |conferring_topic_id, privilege|
      conferring_topic_id == parent_id && privilege.key == 'training.subtopics.grant_trainer'
    end
  end

  # Every topic this member may appoint or remove trainers for, for the pickers in the UI.
  def manageable_trainer_topics
    candidates = can?(:'training.grant_trainer') ? TrainingTopic.all : subtopics_of_grant_trainer_topics
    candidates.order(:name).select { |topic| may_manage_trainer_capability?(topic) }
  end

  # Recording or revoking training for a topic, subject to the no-escalation rule.
  def may_record_training?(topic)
    return false unless training_topics.include?(topic) || can?(:'training.record', topic: topic)

    may_confer?(topic, member_sources: %w[trained_in])
  end

  def may_revoke_training?(topic)
    return false unless can?(:'training.revoke', topic: topic)

    may_confer?(topic, member_sources: %w[trained_in])
  end

  # Privileges conferred by every topic this member holds, as [topic_id, privilege] pairs.
  # Cached per instance; call reset_privilege_cache! after changing the member's training.
  def conferred_privileges
    @conferred_privileges ||= build_conferred_privileges
  end

  def conferring_topic_ids_for(privilege_keys)
    conferred_privileges.filter_map { |topic_id, privilege| topic_id if privilege_keys.include?(privilege.key) }.uniq
  end

  def reset_privilege_cache!
    @conferred_privileges = nil
    @global_privilege_keys = nil
  end

  # Members conferred a privilege through a role, ignoring the is_admin bypass.
  # Used for notification routing, where admin status says nothing about job function.
  def self.with_privilege(privilege_key)
    attachments = TrainingTopicRole.joins(role: :privileges).where(privileges: { key: privilege_key.to_s })
    trained = Training.active.where(training_topic_id: attachments.trained_in.select(:training_topic_id))
                      .select(:trainee_id)
    trainers = TrainerCapability.where(training_topic_id: attachments.can_train.select(:training_topic_id))
                                .select(:user_id)

    where(id: trained).or(where(id: trainers))
  end

  # Get training topics with links that the user is trained in
  # Returns topics ordered alphabetically by name, only those with at least one link
  def training_topics_with_links
    trained_topic_ids = trainings_as_trainee.pluck(:training_topic_id).uniq
    return [] if trained_topic_ids.empty?

    TrainingTopic.where(id: trained_topic_ids)
                 .joins(:links)
                 .distinct
                 .includes(:links)
                 .order(:name)
  end

  # Get documents available to this user based on their training or show_on_all_profiles flag
  # Returns deduplicated list ordered alphabetically by title
  def available_documents
    # Get all training topic IDs the user is trained in
    trained_topic_ids = trainings_as_trainee.pluck(:training_topic_id).uniq

    # Get documents shown to all profiles OR associated with trained topics
    if trained_topic_ids.empty?
      Document.where(show_on_all_profiles: true).ordered
    else
      Document.left_joins(:document_training_topics)
              .where(
                'documents.show_on_all_profiles = ? OR document_training_topics.training_topic_id IN (?)',
                true,
                trained_topic_ids
              )
              .distinct
              .ordered
    end
  end

  # Get the most recent payment date across all payment sources
  def most_recent_payment_date
    dates = []
    dates << last_payment_date if last_payment_date.present?
    dates << recharge_most_recent_payment_date.to_date if recharge_most_recent_payment_date.present?

    latest_paypal = paypal_payments.maximum(:transaction_time)
    latest_recharge = recharge_payments.maximum(:processed_at)
    latest_cash = cash_payments.maximum(:paid_on)
    dates << latest_paypal.to_date if latest_paypal.present?
    dates << latest_recharge.to_date if latest_recharge.present?
    dates << latest_cash if latest_cash.present?

    dates.compact.max
  end

  # Next billing-cycle boundary (paying) or end of limited guest/sponsored access, persisted on `dues_due_at`.
  def next_payment_date
    dues_due_at&.to_date
  end

  # When the next payment is due after a payment on anchor_date, given the plan's billing frequency.
  def self.dues_due_at_from_payment_cycle(anchor_date, plan)
    return nil if anchor_date.blank? || plan.blank?

    duration = plan.billing_cycle_duration
    return nil if duration.blank?

    d = anchor_date.to_date + duration
    d&.in_time_zone&.beginning_of_day
  end

  def limited_guest_or_sponsored_access_expired?
    dues_due_at.present? && dues_due_at < Time.current
  end

  # How long after a payment the user is still considered current.
  # Based on the membership plan's billing cycle plus a small grace window.
  # Returns nil for one-time plans (payment never expires).
  # Falls back to MembershipSetting.planless_payment_window_days when no plan is assigned.
  def payment_currency_window(billing_plan: nil)
    plan = billing_plan || membership_plan
    cycle = plan&.billing_cycle_duration
    return cycle + MembershipSetting.payment_currency_buffer_days.days if cycle

    plan&.billing_frequency == 'one-time' ? nil : MembershipSetting.planless_payment_window_days.days
  end

  # Check if user is within the reactivation grace period
  def within_reactivation_grace_period?
    return false unless dues_status == 'lapsed'

    last_payment = most_recent_payment_date
    return false if last_payment.blank?

    grace_months = MembershipSetting.reactivation_grace_period_months
    cutoff_date = grace_months.months.ago.to_date
    last_payment >= cutoff_date
  end

  # Calculate when the reactivation grace period expires
  def reactivation_expires_on
    return nil unless dues_status == 'lapsed'

    last_payment = most_recent_payment_date
    return nil if last_payment.blank?

    grace_months = MembershipSetting.reactivation_grace_period_months
    last_payment + grace_months.months
  end

  # Check if user is lapsed and past the grace period (needs re-orientation)
  def past_reactivation_grace_period?
    return false unless dues_status == 'lapsed'

    last_payment = most_recent_payment_date
    # If no payment history, they're past the grace period
    return true if last_payment.blank?

    grace_months = MembershipSetting.reactivation_grace_period_months
    cutoff_date = grace_months.months.ago.to_date
    last_payment < cutoff_date
  end

  # Use username in URLs instead of ID
  def to_param
    username.presence || id.to_s
  end

  def generate_login_token!
    expiry = if admin?
               MembershipSetting.admin_login_link_expiry_minutes.minutes.from_now
             else
               MembershipSetting.login_link_expiry_hours.hours.from_now
             end
    update!(
      login_token: SecureRandom.alphanumeric(64),
      login_token_expires_at: expiry
    )
  end

  def clear_login_token!
    update!(login_token: nil, login_token_expires_at: nil)
  end

  def login_token_expired?
    login_token_expires_at.present? && login_token_expires_at <= Time.current
  end

  def login_token_active?
    login_token.present? && !login_token_expired?
  end

  # Called when a PaypalPayment is linked to this User.
  # Handles payer ID, email syncing, payment type, membership status, and plan matching.
  # Also links all other PayPal payments with the same payer_id.
  def on_paypal_payment_linked(payment)
    return if payment.blank?

    updates = {}

    # Set paypal_account_id from the payment's payer_id
    updates[:paypal_account_id] = payment.payer_id if payment.payer_id.present? && paypal_account_id != payment.payer_id

    # Sync email from payment
    merge_email_from_external_source(payment.payer_email, updates)

    # Set payment_type to 'paypal'
    updates[:payment_type] = 'paypal' if payment_type != 'paypal'

    # A charge on or after the last paid-on date retires the cancellation link. The
    # siblings linked below are not recorded, so they must not retire it.
    note_cancellation_link_payment!(payment.transaction_time, updates)

    # Update payment dates, membership status, and try to match plan
    apply_payment_updates({ time: payment.transaction_time, amount: payment.amount }, updates, first_seen: true)

    # Apply all updates at once
    update!(updates) if updates.any?

    # Link all other PayPal payments with the same payer_id to this user
    link_all_paypal_payments_by_payer_id(payment.payer_id)

    # Create payment events for all linked PayPal payments
    ensure_paypal_payment_events(payment.payer_id)
  end

  # Called when a RechargePayment is linked to this User.
  # Handles customer ID, email syncing, payment type, membership status, and plan matching.
  # Also links all other Recharge payments with the same customer_id.
  def on_recharge_payment_linked(payment)
    return if payment.blank?

    updates = {}

    # Set recharge_customer_id from the payment's customer_id
    if payment.customer_id.present? && recharge_customer_id != payment.customer_id.to_s
      updates[:recharge_customer_id] = payment.customer_id.to_s
    end

    # Sync email from payment
    merge_email_from_external_source(payment.customer_email, updates)

    # Set payment_type to 'recharge'
    updates[:payment_type] = 'recharge' if payment_type != 'recharge'

    apply_linked_recharge_payment(payment, updates) unless refunded_recharge_payment?(payment)

    # Apply all updates at once
    update!(updates) if updates.any?

    # Link all other Recharge payments with the same customer_id to this user
    link_all_recharge_payments_by_customer_id(payment.customer_id)

    # Create payment events for all linked Recharge payments
    ensure_recharge_payment_events(payment.customer_id)
  end

  def refunded_recharge_payment?(payment)
    payment.status.to_s.upcase.in?(%w[REFUNDED PARTIALLY_REFUNDED])
  end

  # A refunded charge is history. Linking it must not count as dues.
  def apply_linked_recharge_payment(payment, updates)
    if payment.processed_at.present?
      payment_date = payment.processed_at.to_date
      if recharge_most_recent_payment_date.nil? || payment_date > recharge_most_recent_payment_date.to_date
        updates[:recharge_most_recent_payment_date] = payment.processed_at
      end
    end

    note_cancellation_link_payment!(payment.processed_at, updates)
    apply_payment_updates({ time: payment.processed_at, amount: payment.amount }, updates, first_seen: true)
  end

  # Sponsored and guest dates are access ends, not bills, so a payment leaves them alone.
  # Everyone else takes the furthest coverage across every payment. A cash payment is
  # measured on its own plan (billing_plan); nothing here pulls a due date earlier.
  def merge_dues_due_at_after_payment!(updates, paid_on, billing_plan: nil)
    state = updates[:membership_state] || membership_state
    return if state.in?(%w[guest_member sponsored_member banned_member deceased_member])

    plan_id = updates[:membership_plan_id] || membership_plan_id
    member_plan = MembershipPlan.find_by(id: plan_id) if plan_id.present?
    coverage = Membership::PaymentCoverage.new(
      self, extra: { paid_on: paid_on, plan: billing_plan }, plan: member_plan
    )
    calculated = coverage.dues_due_at
    if calculated
      updates[:dues_due_at] = [dues_due_at, calculated].compact.max
    elsif member_plan&.billing_frequency == 'one-time'
      updates[:dues_due_at] = nil
    end
  end

  def maybe_match_plan_from_payment_amount!(updates, payment_amount)
    return unless membership_plan_id.blank? && payment_amount.present? && payment_amount.positive?

    matched_plan = find_matching_membership_plan(payment_amount)
    updates[:membership_plan_id] = matched_plan.id if matched_plan
  end

  # Find a membership plan that matches the given payment amount
  # Only matches primary plans for the primary plan slot
  def find_matching_membership_plan(amount)
    return nil if amount.blank? || amount <= 0

    plans = MembershipPlan.primary

    # Try exact match first
    exact_match = plans.find { |p| p.cost == amount }
    return exact_match if exact_match

    # Try matching within a small tolerance (for rounding differences)
    tolerance = 0.50
    close_match = plans.find { |p| (p.cost - amount).abs <= tolerance }
    return close_match if close_match

    nil
  end

  # Get all membership plans (primary + supplementary)
  def all_membership_plans
    plans = []
    plans << membership_plan if membership_plan.present?
    plans + supplementary_plans.order(:name).to_a
  end

  # Add a supplementary plan to this user (idempotent)
  def add_supplementary_plan(plan)
    return false unless plan&.supplementary?
    return true if supplementary_plans.include?(plan)

    user_supplementary_plans.create(membership_plan: plan)
    true
  end

  # Remove a supplementary plan from this user
  def remove_supplementary_plan(plan)
    user_supplementary_plans.where(membership_plan: plan).destroy_all
  end

  # Check if user has a specific plan (primary or supplementary)
  def has_plan?(plan)
    membership_plan_id == plan.id || supplementary_plans.exists?(plan.id)
  end

  # Find user by username or ID
  def self.find_by_param(param)
    find_by(username: param) || find(param)
  end

  # Returns which greeting option is currently active: 'full_name', 'username', 'custom', or 'do_not_greet'
  def greeting_option
    return 'full_name' if use_full_name_for_greeting?
    return 'username' if use_username_for_greeting?
    return 'do_not_greet' if do_not_greet?

    'custom'
  end

  before_validation :generate_username_if_blank
  before_validation :set_membership_start_date, on: :create
  before_validation :activate_new_service_account, on: :create
  before_validation :apply_sponsored_guest_duration_months
  before_save :set_extra_email_lookup_digests
  before_save :ensure_greeting_name_mutual_exclusivity
  before_save :clear_greeting_name_if_do_not_greet
  before_save :auto_fill_greeting_name
  before_save :clear_legacy_if_meaningful_data
  before_save :clear_mailing_coordinates_if_address_changed
  before_save :mark_authentik_dirty_if_needed
  after_save :update_greeting_name_on_source_change
  after_create_commit :journal_created!
  after_create_commit :provision_to_authentik
  after_create_commit :sync_application_group_memberships_on_create
  after_create_commit :enqueue_mailing_geocoding_if_needed
  after_update_commit :journal_updated!
  after_update_commit :sync_authentik_user_if_needed
  after_update_commit :sync_application_group_memberships_on_update
  after_update_commit :sync_complimentary_add_ons
  after_update_commit :enqueue_mailing_geocoding_if_needed
  after_update_commit :enqueue_access_controller_sync_on_key_access_change

  private

  def enqueue_access_controller_sync_on_key_access_change
    return unless saved_change_to_key_access_paused?

    AccessControllerMemberKeysSyncJob.perform_later(Current.actor&.id)
  end

  # Which topics can satisfy a topic-scoped check against this one: the topic itself, plus its
  # parent, whose privileges reach one level down into its subtopics.
  def privilege_conferring_topic_ids(topic)
    return [topic.id, topic.parent_id].compact if topic.is_a?(TrainingTopic)

    topic_id = topic.to_i
    [topic_id, TrainingTopic.where(id: topic_id).pick(:parent_id)].compact
  end

  def subtopics_of_grant_trainer_topics
    parent_ids = conferred_privileges.filter_map do |topic_id, privilege|
      topic_id if privilege.key == 'training.subtopics.grant_trainer'
    end
    TrainingTopic.where(parent_id: parent_ids.uniq)
  end

  def build_conferred_privileges
    sources = held_topic_member_sources
    return [] if sources.empty?

    attachments = TrainingTopicRole.includes(role: :privileges).where(training_topic_id: sources.keys)
    attachments.flat_map do |attachment|
      next [] unless sources.fetch(attachment.training_topic_id, []).include?(attachment.member_source)

      attachment.role.privileges.map { |privilege| [attachment.training_topic_id, privilege] }
    end
  end

  # Which conferral sources this member satisfies for each topic they hold. A paused
  # training confers nothing until it is resumed.
  def held_topic_member_sources
    sources = {}
    trainings_as_trainee.active.distinct.pluck(:training_topic_id).each do |topic_id|
      (sources[topic_id] ||= []) << 'trained_in'
    end
    trainer_capabilities.distinct.pluck(:training_topic_id).each do |topic_id|
      (sources[topic_id] ||= []) << 'can_train'
    end
    sources
  end

  # Merge an email from an external source (Slack, PayPal, Recharge, etc.)
  # If user has no email, sets it. If different, adds to extra_emails.
  def merge_email_from_external_source(external_email, updates = {})
    return updates if external_email.blank?

    external_email_normalized = external_email.to_s.strip.downcase

    if email.blank?
      # User has no email, set it from external source
      updates[:email] = external_email
    elsif email.downcase != external_email_normalized
      # User has different primary email, add to extra_emails if not already there
      current_extra_emails = extra_emails || []
      unless current_extra_emails.map(&:downcase).include?(external_email_normalized)
        updates[:extra_emails] = current_extra_emails + [external_email]
      end
    end

    updates
  end

  # Older than the last paid-on date means this charge was already on the books. A
  # payment on that date still counts: last_payment_on does not move for it.
  def note_cancellation_link_payment!(paid_at, updates)
    return unless payment_retires_cancellation_link?(paid_at)

    updates[:cancellation_link_sequence] = cancellation_link_sequence.to_i + 1
  end

  def payment_retires_cancellation_link?(paid_at)
    return false if paid_at.blank?
    return true if last_payment_on.blank?

    paid_at.to_date >= last_payment_on
  end

  # update_all skips callbacks, so a sibling dated on or after the last paid-on date
  # would otherwise stay invisible to the cancellation link.
  def link_unlinked_payments!(relation, column)
    unlinked = relation.where(user_id: nil)
    retires_link = unlinked.where.not(column => nil).pluck(column).any? do |paid_at|
      payment_retires_cancellation_link?(paid_at)
    end
    unlinked.update_all(user_id: id)
    update!(cancellation_link_sequence: cancellation_link_sequence.to_i + 1) if retires_link
  end

  # Link all Recharge payments with the given customer_id to this user.
  # Uses update_all to avoid triggering callbacks (which would cause infinite recursion).
  def link_all_recharge_payments_by_customer_id(customer_id)
    return if customer_id.blank?

    link_unlinked_payments!(RechargePayment.where(customer_id: customer_id.to_s), :processed_at)
  end

  # Link all PayPal payments with the given payer_id to this user.
  # Uses update_all to avoid triggering callbacks (which would cause infinite recursion).
  def link_all_paypal_payments_by_payer_id(payer_id)
    return if payer_id.blank?

    link_unlinked_payments!(PaypalPayment.where(payer_id: payer_id.to_s), :transaction_time)
  end

  # Find or create PaymentEvent records for all PayPal payments with the given payer_id.
  # Updates existing orphaned events (user_id nil) and creates missing ones.
  def ensure_paypal_payment_events(payer_id)
    return if payer_id.blank?

    PaypalPayment.where(payer_id: payer_id.to_s, user_id: id).find_each do |pp|
      pe = PaymentEvent.find_or_create_by!(source: 'paypal', external_id: pp.paypal_id,
                                           event_type: 'payment') do |event|
        event.user = self
        event.amount = pp.amount
        event.currency = pp.currency || 'USD'
        event.occurred_at = pp.transaction_time || pp.created_at
        event.details = pp.payment_event_details
        event.paypal_payment = pp
      end
      pe.update!(user: self) if pe.user_id != id
    end
  end

  # Find or create PaymentEvent records for all Recharge payments with the given customer_id.
  # Updates existing orphaned events (user_id nil) and creates missing ones.
  def ensure_recharge_payment_events(customer_id)
    return if customer_id.blank?

    RechargePayment.where(customer_id: customer_id.to_s, user_id: id).find_each do |rp|
      # A refunded charge is not a payment. Filing one would make returned_after?
      # treat the link as the member coming back.
      next if refunded_recharge_payment?(rp)

      pe = PaymentEvent.find_or_create_by!(
        source: 'recharge', external_id: rp.recharge_id, event_type: 'payment'
      ) do |event|
        event.user = self
        event.amount = rp.amount
        event.currency = rp.currency || 'USD'
        event.occurred_at = rp.processed_at || rp.created_at
        event.details = "Recharge payment from #{rp.customer_name || rp.customer_email}"
        event.recharge_payment = rp
      end
      pe.update!(user: self) if pe.user_id != id
    end
  end

  def generate_username_if_blank
    return if self[:username].present?
    return if full_name.blank?

    # Generate base username from full name: lowercase, remove special chars and spaces
    base_username = full_name.downcase
                             .gsub(/[^a-z0-9\s]/, '') # Remove special characters
                             .gsub(/\s+/, '')         # Remove all whitespace
                             .truncate(50, omission: '') # Limit length

    return if base_username.blank?

    # Find a unique username
    candidate = base_username
    counter = 1

    while User.where(username: candidate).where.not(id: id).exists?
      candidate = "#{base_username}#{counter}"
      counter += 1
    end

    self.username = candidate
  end

  def set_membership_start_date
    self.membership_start_date ||= Date.current
  end

  def journal_created!
    changes = saved_changes_to_json_hash
    # Ensure changes_json is never empty
    changes = { '_system_note' => { 'from' => nil, 'to' => 'User record created' } } if changes.empty?

    Journal.create!(
      user: self,
      actor_user: Current.actor, # nil when done by system (login, sync, etc.)
      action: 'created',
      changes_json: changes,
      changed_at: Time.current
    )
  end

  def journal_updated!
    # Skip if only noisy/internal fields changed
    return if saved_changes.except('updated_at', 'authentik_dirty', *JOURNAL_DERIVED_ATTRIBUTES).empty?

    # Skip journal when only change is marking as legacy (legacy false -> true).
    # We DO want a journal entry when un-marking legacy (true -> false).
    if saved_changes.key?('legacy')
      _, to = saved_changes['legacy']
      other_changes = saved_changes.except('updated_at', 'authentik_dirty', 'legacy',
                                           *JOURNAL_DERIVED_ATTRIBUTES)
      return if to == true && other_changes.empty?
    end

    changes = saved_changes_to_json_hash
    # Ensure changes_json is never empty
    changes = { '_system_note' => { 'from' => nil, 'to' => 'User record updated' } } if changes.empty?

    Journal.create!(
      user: self,
      actor_user: Current.actor, # nil when done by system (login, sync, etc.)
      action: 'updated',
      changes_json: changes,
      changed_at: Time.current
    )
  end

  def saved_changes_to_json_hash
    # Convert saved_changes to a { attr => { from: old, to: new } } structure,
    # and filter out noisy attributes.
    filtered = saved_changes.except('updated_at', 'created_at', 'last_synced_at', 'authentik_dirty',
                                    *JOURNAL_DERIVED_ATTRIBUTES)
    filtered.to_h do |attr, (from, to)|
      [attr, { 'from' => from, 'to' => to }]
    end
  end

  def extra_emails_format
    return if extra_emails.blank?

    extra_emails.each do |email|
      errors.add(:extra_emails, "contains invalid email: #{email}") unless email.match?(URI::MailTo::EMAIL_REGEXP)
    end
  end

  def apply_sponsored_guest_duration_months
    return unless membership_state.in?(%w[guest_member sponsored_member])
    return if sponsored_guest_duration_months.blank?

    months = sponsored_guest_duration_months.to_i
    self.dues_due_at = months.positive? ? Time.current + months.months : nil
  end

  # Auto-remove legacy flag when the account *gets* meaningful payment/membership data.
  # Only triggers when the relevant fields are actually changing in this save,
  # not when legacy itself is being set on a record that already has some data.
  # This triggers a journal entry (un-marking legacy is journaled).
  def clear_legacy_if_meaningful_data
    return unless legacy?

    # Only auto-clear if one of the meaningful data fields is changing in this save
    meaningful_fields = %w[membership_plan_id last_payment_date recharge_most_recent_payment_date
                           membership_state is_sponsored dues_due_at]
    return unless changes.keys.intersect?(meaningful_fields)

    has_plan = membership_plan_id.present?
    has_payment_date = last_payment_date.present? || recharge_most_recent_payment_date.present?
    has_determined_membership = membership_state != 'unknown'

    return unless has_plan || has_payment_date || has_determined_membership || is_sponsored?

    self.legacy = false
  end

  def clear_greeting_name_if_do_not_greet
    self.greeting_name = nil if do_not_greet?
  end

  def auto_fill_greeting_name
    return if do_not_greet?

    if use_full_name_for_greeting?
      self.greeting_name = full_name if full_name.present?
    elsif use_username_for_greeting?
      self.greeting_name = username if username.present?
    end
  end

  def update_greeting_name_on_source_change
    # Update greeting_name if the source field changed and the corresponding boolean is set
    return if do_not_greet?

    if saved_change_to_full_name? && use_full_name_for_greeting?
      update_column(:greeting_name, full_name) if full_name.present?
    elsif (saved_change_to_authentik_id? || saved_change_to_username?) && use_username_for_greeting?
      update_column(:greeting_name, username) if username.present?
    end
  end

  def ensure_greeting_name_mutual_exclusivity
    if do_not_greet?
      self.use_full_name_for_greeting = false
      self.use_username_for_greeting = false
      return
    end

    self.use_username_for_greeting = false if use_full_name_for_greeting? && use_username_for_greeting?

    self.do_not_greet = false if use_full_name_for_greeting? || use_username_for_greeting?
  end

  # Fields that correspond to Authentik user attributes
  AUTHENTIK_SYNCABLE_FIELDS = (
    Authentik::UserSync::SYNCABLE_FIELDS + Authentik::UserSync::ATTRIBUTE_SYNC_FIELDS
  ).freeze
  private_constant :AUTHENTIK_SYNCABLE_FIELDS

  # Mark user as needing sync to Authentik when syncable fields change
  def mark_authentik_dirty_if_needed
    return if Current.skip_authentik_sync

    changed = changes.keys & AUTHENTIK_SYNCABLE_FIELDS
    return if changed.empty?

    self.authentik_dirty = true
  end

  def clear_mailing_coordinates_if_address_changed
    return unless will_save_change_to_mailing_address?

    self.mailing_latitude = nil
    self.mailing_longitude = nil
    self.mailing_geocoded_at = nil
  end

  def enqueue_mailing_geocoding_if_needed
    return unless saved_change_to_mailing_address?
    return if mailing_address.blank?

    MemberGeocodingJob.perform_later(id)
  end

  def provision_to_authentik
    return if Current.skip_authentik_sync

    Authentik::ProvisionUserJob.perform_later(id)
  end

  def sync_authentik_user_if_needed
    return if Current.skip_authentik_sync

    changed_fields = saved_changes.keys & AUTHENTIK_SYNCABLE_FIELDS
    return if changed_fields.empty?

    if authentik_id.present?
      Authentik::UserSyncJob.perform_later(id, changed_fields)
    else
      Authentik::ProvisionUserJob.perform_later(id)
    end
  end

  def sync_complimentary_add_ons
    return if Current.skip_authentik_sync

    sources = complimentary_group_sources
    return if sources.empty?

    AddOns::ComplimentarySync.call(self, groups: ApplicationGroup.where(member_source: sources))
  end

  def complimentary_group_sources
    sources = []
    sources << 'active_members' if saved_change_to_active?
    sources << 'admin_members' if saved_change_to_is_admin?
    sources.concat(unbanned_group_sources)
    sources.uniq
  end

  def unbanned_group_sources
    return [] unless saved_change_to_membership_status?

    old_status, new_status = saved_change_to_membership_status
    old_status == 'banned' || new_status == 'banned' ? %w[unbanned_members active_members] : []
  end

  def sync_application_group_memberships_on_create
    return if Current.skip_authentik_sync

    sources = %w[all_members]
    sources << 'active_members' if active?
    sources << 'unbanned_members' unless banned?
    sources << 'admin_members' if is_admin?

    Authentik::ApplicationGroupMembershipSyncJob.perform_later(sources)
  end

  def sync_application_group_memberships_on_update
    return if Current.skip_authentik_sync

    sources = []

    sources << 'active_members' if saved_change_to_active?

    if saved_change_to_membership_status?
      old_status, new_status = saved_change_to_membership_status
      if old_status == 'banned' || new_status == 'banned'
        sources << 'unbanned_members'
        sources << 'active_members' unless sources.include?('active_members')
      end
    end

    sources << 'admin_members' if saved_change_to_is_admin?

    if saved_change_to_authentik_id? && authentik_id.present?
      sources << 'all_members'
      sources << 'active_members' if active?
      sources << 'unbanned_members' unless banned?
      sources << 'admin_members' if is_admin?
    end

    return if sources.empty?

    sources << 'all_members'
    Authentik::ApplicationGroupMembershipSyncJob.perform_later(sources.uniq)
  end

  # A service account's activeness is set by hand rather than projected from a membership, and
  # the column defaults to inactive — which left a new one, and every API token it held, refused
  # until someone found the Activate button. One created without saying otherwise starts active.
  def activate_new_service_account
    self.active = true if service_account? && !active_came_from_user?
  end
end
