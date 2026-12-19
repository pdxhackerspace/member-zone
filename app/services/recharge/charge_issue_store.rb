module Recharge
  # Failed and in-flight charges live here, not in recharge_payments. A row in that table
  # is treated as money that arrived.
  class ChargeIssueStore
    include UserNameMatcher

    def self.upsert(attrs)
      new.upsert(attrs)
    end

    def self.resolve(recharge_id)
      issue = RechargeChargeIssue.find_by(recharge_id: recharge_id.to_s)
      return if issue.nil? || issue.resolved?

      issue.update!(resolved_at: Time.current)
      issue
    end

    # A later successful charge is a new Recharge id. Close older ERROR issues for the
    # same subscription so a recovered member does not keep a max-retry alert. An add-on
    # payment must not clear a membership failure.
    def self.resolve_prior_failures(user_id:, customer_id:, before:, subscription_ids:)
      ids = Array(subscription_ids).map(&:to_s).compact_blank
      return if ids.empty?

      scope = RechargeChargeIssue.failing
      scope = if user_id.present?
                scope.where(user_id: user_id)
              elsif customer_id.present?
                scope.where(customer_id: customer_id.to_s)
              else
                return
              end
      scope = scope.where('COALESCE(last_attempt_at, created_at) < ?', before) if before.present?
      matching = scope.select { |issue| subscription_ids_for(issue.raw_attributes).intersect?(ids) }
      RechargeChargeIssue.where(id: matching.map(&:id)).update_all(resolved_at: Time.current, updated_at: Time.current)
    end

    def self.subscription_ids_for(raw)
      raw = raw.to_h.stringify_keys
      ids = [raw['subscription_id']]
      Array(raw['line_items']).each { |item| ids << item['subscription_id'] if item.is_a?(Hash) }
      ids.compact_blank.map(&:to_s).uniq
    end

    def upsert(attrs)
      attrs = attrs.to_h.symbolize_keys
      return if attrs[:recharge_id].blank?
      return resolve_successful(attrs[:recharge_id]) if successful_payment?(attrs[:recharge_id])

      record = RechargeChargeIssue.find_or_initialize_by(recharge_id: attrs[:recharge_id].to_s)
      record.assign_attributes(issue_attributes(attrs))
      record.user = match_user(attrs) || record.user
      record.resolved_at = skipped?(attrs) ? (record.resolved_at || Time.current) : nil
      record.last_synced_at = Time.current
      record.save!
      record
    end

    private

    def issue_attributes(attrs)
      {
        customer_id: attrs[:customer_id].presence,
        status: attrs[:status].to_s.upcase.presence,
        error_type: attrs[:error_type].presence,
        error_message: attrs[:error_message].presence,
        attempts: attrs[:attempts].to_i,
        scheduled_at: attrs[:scheduled_at],
        next_retry_at: attrs[:retry_date] || attrs[:next_retry_at],
        last_attempt_at: attrs[:last_attempt_at],
        raw_attributes: attrs[:raw_attributes].presence || {}
      }
    end

    def match_user(attrs)
      find_user_by_customer_id(attrs[:customer_id]) ||
        find_user_by_email(attrs[:customer_email]) ||
        find_user_by_name(attrs[:customer_name])
    end

    def find_user_by_customer_id(customer_id)
      return if customer_id.blank?

      User.find_by(recharge_customer_id: customer_id.to_s)
    end

    def find_user_by_email(email)
      normalized = email.to_s.strip.downcase
      return if normalized.blank?

      User.by_any_email(normalized).first
    end

    def successful_payment?(recharge_id)
      RechargePayment.exists?(recharge_id: recharge_id.to_s)
    end

    def resolve_successful(recharge_id)
      self.class.resolve(recharge_id)
    end

    def skipped?(attrs)
      attrs[:status].to_s.upcase == 'SKIPPED'
    end
  end
end
