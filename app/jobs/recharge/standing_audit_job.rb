module Recharge
  class StandingAuditJob < ApplicationJob
    queue_as :default

    def perform
      findings = Recharge::StandingAudit.call
      Rails.logger.info("[Recharge::StandingAuditJob] #{findings.size} finding(s)")
    end
  end
end
