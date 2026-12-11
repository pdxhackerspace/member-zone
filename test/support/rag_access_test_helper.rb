# Helpers for tests of the chatbot vocabulary endpoint and its shared secret.
module RagAccessTestHelper
  RAG_TEST_TOKEN = 'rag-test-token'.freeze

  def with_rag_token(token = RAG_TEST_TOKEN)
    original = ENV.fetch(RagAccess::TOKEN_ENV, nil)
    if token.nil?
      ENV.delete(RagAccess::TOKEN_ENV)
    else
      ENV[RagAccess::TOKEN_ENV] = token
    end
    yield
  ensure
    if original.nil?
      ENV.delete(RagAccess::TOKEN_ENV)
    else
      ENV[RagAccess::TOKEN_ENV] = original
    end
  end

  def rag_headers(token = RAG_TEST_TOKEN)
    { 'Authorization' => "Bearer #{token}" }
  end
end
