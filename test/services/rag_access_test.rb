require 'test_helper'
require 'support/rag_access_test_helper'

class RagAccessTest < ActiveSupport::TestCase
  include RagAccessTestHelper

  test 'a blank or missing secret leaves machine access off' do
    with_rag_token(nil) do
      assert_not RagAccess.enabled?
      assert_not RagAccess.accepted?(authorization: nil, query_token: 'anything')
    end

    with_rag_token('   ') do
      assert_not RagAccess.enabled?
      assert_not RagAccess.rejected?(authorization: nil, query_token: '   ')
      assert RagAccess.rejected?(authorization: nil, query_token: 'nope')
    end
  end

  test 'the query parameter and the bearer header each match on their own' do
    with_rag_token do
      assert RagAccess.accepted?(authorization: nil, query_token: RAG_TEST_TOKEN)
      assert RagAccess.accepted?(authorization: "Bearer #{RAG_TEST_TOKEN}", query_token: nil)
      assert RagAccess.accepted?(authorization: "bearer #{RAG_TEST_TOKEN}", query_token: nil)
    end
  end

  test 'a wrong value is rejected, including one of a different length' do
    with_rag_token do
      assert RagAccess.rejected?(authorization: nil, query_token: 'nope')
      assert RagAccess.rejected?(authorization: 'Bearer nope', query_token: nil)
      assert RagAccess.rejected?(authorization: nil, query_token: 'x')
      assert_not RagAccess.valid_token?('x')
    end
  end

  test 'when both are sent, both have to match' do
    with_rag_token do
      assert RagAccess.accepted?(authorization: "Bearer #{RAG_TEST_TOKEN}", query_token: RAG_TEST_TOKEN)
      assert RagAccess.rejected?(authorization: 'Bearer something-else', query_token: RAG_TEST_TOKEN)
      assert RagAccess.rejected?(authorization: "Bearer #{RAG_TEST_TOKEN}", query_token: 'something-else')
    end
  end

  test 'nothing but the vocabulary endpoint consults the secret' do
    offenders = Rails.root.glob('app/**/*.rb').filter_map do |path|
      next if path.to_s.end_with?('app/services/rag_access.rb', 'app/controllers/rag_controller.rb')

      source = path.read
      next unless source.include?('RagAccess') || source.include?('RAG_TOKEN')

      path.relative_path_from(Rails.root).to_s
    end

    assert_empty offenders
  end
end
