require 'test_helper'

module Recharge
  class WebhookSignatureTest < ActiveSupport::TestCase
    SECRET = 'recharge-secret'.freeze
    BODY = '{"subscription":{"id":1}}'.freeze

    test 'accepts the documented hex digest of secret plus body' do
      headers = { 'X-Recharge-Hmac-Sha256' => Digest::SHA256.hexdigest("#{SECRET}#{BODY}") }

      assert WebhookSignature.valid?(secret: SECRET, body: BODY, headers: headers)
    end

    test 'rejects a Base64 HMAC of the body' do
      hmac = Base64.strict_encode64(OpenSSL::HMAC.digest('sha256', SECRET, BODY))
      headers = { 'X-Recharge-Hmac-Sha256' => hmac }

      assert_not WebhookSignature.valid?(secret: SECRET, body: BODY, headers: headers)
    end

    test 'accepts a current timestamp-bound signature' do
      timestamp = Time.now.to_i
      digest = OpenSSL::HMAC.hexdigest('sha256', SECRET, "#{timestamp}.#{BODY}")
      headers = { 'X-Recharge-Webhook-Signature' => "t=#{timestamp},v1=#{digest}" }

      assert WebhookSignature.valid?(secret: SECRET, body: BODY, headers: headers)
    end

    test 'rejects a timestamp-bound signature outside the replay window' do
      timestamp = 3.days.ago.to_i
      digest = OpenSSL::HMAC.hexdigest('sha256', SECRET, "#{timestamp}.#{BODY}")
      headers = { 'X-Recharge-Webhook-Signature' => "t=#{timestamp},v1=#{digest}" }

      assert_not WebhookSignature.valid?(secret: SECRET, body: BODY, headers: headers)
    end
  end
end
