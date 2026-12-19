module Recharge
  class WebhookHealthJob < ApplicationJob
    queue_as :default

    def perform
      return unless RechargeConfig.enabled?

      Recharge::WebhookRegistry.call
    end
  end
end
