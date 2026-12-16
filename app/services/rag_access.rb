# Shared secret for machine clients of GET /rag.json. See docs/rag.md.
#
# Unset, the endpoint stays login-only. Set, a client may present RAG_TOKEN as ?token=
# or Authorization: Bearer. The secret authenticates this endpoint only: it is not a
# session, not a member API token, and nothing else reads it.
module RagAccess
  TOKEN_ENV = 'RAG_TOKEN'.freeze
  REALM = 'Bearer realm="Member Zone vocabulary"'.freeze

  class << self
    def token
      ENV.fetch(TOKEN_ENV, '').strip.presence
    end

    def enabled?
      token.present?
    end

    # Header and query parameter are both credentials when both are sent, so a wrong
    # header cannot ride along on a correct query string (or the reverse).
    def accepted?(authorization:, query_token:)
      presented = presented_tokens(authorization, query_token)
      presented.any? && presented.all? { |value| valid_token?(value) }
    end

    def rejected?(authorization:, query_token:)
      presented_tokens(authorization, query_token).any? && !accepted?(authorization:, query_token:)
    end

    def valid_token?(provided)
      expected = token
      expected.present? && provided.present? &&
        ActiveSupport::SecurityUtils.secure_compare(expected, provided.to_s)
    end

    private

    def presented_tokens(authorization, query_token)
      tokens = []
      bearer = authorization.to_s[/\ABearer\s+(\S+)\z/i, 1]
      tokens << bearer if bearer.present?
      tokens << query_token if query_token.present?
      tokens
    end
  end
end
