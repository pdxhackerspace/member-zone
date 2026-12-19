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

    def upsert(attrs)
      attrs = attrs.to_h.symbolize_keys
      return if attrs[:recharge_id].blank?

      record = RechargeChargeIssue.find_or_initialize_by(recharge_id: attrs[:recharge_id].to_s)
      record.assign_attributes(issue_attributes(attrs))
      record.user = match_user(attrs) || record.user
      record.resolved_at = nil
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
  end
end
