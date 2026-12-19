require 'digest'

module Recharge
  # Recharge signs every delivery twice. The timestamp-bound header is an HMAC over
  # "<t>.<body>". The legacy X-Recharge-Hmac-Sha256 header is a hex SHA-256 of the
  # client secret followed by the raw body — not an HMAC, despite the name.
  class WebhookSignature
    REPLAY_WINDOW = 48.hours

    def self.valid?(secret:, body:, headers:)
      new(secret, body, headers).valid?
    end

    def initialize(secret, body, headers)
      @secret = secret.to_s
      @body = body.to_s
      @headers = headers
    end

    def valid?
      return timestamp_valid? if timestamp_header.present?

      legacy_valid?
    end

    private

    def timestamp_valid?
      parts = parse_signature(timestamp_header)
      timestamp = Integer(parts['t'], exception: false)
      provided = parts['v1'].to_s
      return false if timestamp.nil? || provided.blank?
      return false if (Time.now.to_i - timestamp).abs > REPLAY_WINDOW

      digest_matches?(hmac_hex("#{timestamp}.#{@body}"), provided)
    end

    def legacy_valid?
      provided = header('X-Recharge-Hmac-Sha256')
      return false if provided.blank?

      digest_matches?(Digest::SHA256.hexdigest("#{@secret}#{@body}"), provided)
    end

    def hmac_hex(payload)
      OpenSSL::HMAC.hexdigest('sha256', @secret, payload)
    end

    def digest_matches?(computed, provided)
      return false unless computed.bytesize == provided.bytesize

      ActiveSupport::SecurityUtils.secure_compare(computed, provided)
    end

    def parse_signature(header)
      header.to_s.split(',').each_with_object({}) do |pair, memo|
        key, value = pair.split('=', 2)
        memo[key.to_s.strip] = value.to_s.strip if key.present?
      end
    end

    def timestamp_header
      header('X-Recharge-Webhook-Signature')
    end

    def header(name)
      @headers[name].presence || @headers[name.downcase].presence
    end
  end
end
