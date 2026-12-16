require 'test_helper'
require 'support/metrics_test_helper'
require 'support/rag_access_test_helper'

class RagControllerTest < ActionDispatch::IntegrationTest
  include MetricsTestHelper
  include RagAccessTestHelper

  setup do
    @original_local_auth_enabled = Rails.application.config.x.local_auth.enabled
    Rails.application.config.x.local_auth.enabled = true
    @original_rag_token = ENV.fetch(RagAccess::TOKEN_ENV, nil)
    ENV.delete(RagAccess::TOKEN_ENV)
  end

  teardown do
    Rails.application.config.x.local_auth.enabled = @original_local_auth_enabled
    if @original_rag_token.nil?
      ENV.delete(RagAccess::TOKEN_ENV)
    else
      ENV[RagAccess::TOKEN_ENV] = @original_rag_token
    end
  end

  # This endpoint used to answer anyone. It exposed unmoderated member-submitted interests
  # and every training topic, including the internal ones that carry privileges.
  test 'requires authentication' do
    get '/rag.json'

    assert_redirected_to login_path
  end

  test 'answers a signed-in member' do
    sign_in_as_plain_member

    get '/rag.json'

    assert_response :success
    assert_equal 'application/json; charset=utf-8', response.content_type
    assert_equal 'no-store', response.headers['Cache-Control']
  end

  test 'omits interests still awaiting review' do
    sign_in_as_plain_member
    pending = Interest.create!(name: 'Unmoderated Suggestion', needs_review: true)

    get '/rag.json'

    assert_not_includes response.parsed_body['interests'], pending.name
    assert_includes response.parsed_body['interests'], interests(:electronics).name
  end

  test 'omits topics not offered to members' do
    sign_in_as_plain_member

    get '/rag.json'

    topics = response.parsed_body['training_topics']
    assert_not_includes topics, training_topics(:electronics).name
    assert_includes topics, training_topics(:laser_cutting).name
  end

  test 'returns interests and training topics as sorted plain strings' do
    sign_in_as_plain_member

    get '/rag.json'

    body = response.parsed_body
    assert_equal %w[interests training_topics], body.keys.sort
    assert_equal body['interests'], body['interests'].sort
    assert_equal body['training_topics'], body['training_topics'].sort
    (body['interests'] + body['training_topics']).each { |value| assert_kind_of String, value }
  end

  test 'a configured secret accepts the query parameter' do
    with_rag_token do
      get '/rag.json', params: { token: RAG_TEST_TOKEN }

      assert_response :success
      assert_includes response.parsed_body['interests'], interests(:electronics).name
      assert_nil session[:user_id]
      assert_includes request.filtered_path, 'token=[FILTERED]'
      assert_not_includes request.filtered_path, RAG_TEST_TOKEN
    end
  end

  test 'a configured secret accepts the bearer header' do
    with_rag_token do
      get '/rag', headers: rag_headers

      assert_response :success
      assert_equal 'application/json; charset=utf-8', response.content_type
    end
  end

  test 'the scheme is case-insensitive' do
    with_rag_token do
      get '/rag.json', headers: { 'Authorization' => "bearer #{RAG_TEST_TOKEN}" }

      assert_response :success
    end
  end

  test 'a machine client gets the same narrowed lists' do
    with_rag_token do
      pending = Interest.create!(name: 'Unmoderated Suggestion', needs_review: true)

      get '/rag.json', params: { token: RAG_TEST_TOKEN }

      body = response.parsed_body
      assert_not_includes body['interests'], pending.name
      assert_not_includes body['training_topics'], training_topics(:electronics).name
      assert_includes body['training_topics'], training_topics(:laser_cutting).name
    end
  end

  test 'a wrong token is refused and does not fall through to the login page' do
    with_rag_token do
      get '/rag.json', params: { token: 'nope' }

      assert_response :unauthorized
      assert_empty response.body
      assert_equal RagAccess::REALM, response.headers['WWW-Authenticate']
    end
  end

  test 'a wrong token is refused even for a signed-in member' do
    with_rag_token do
      sign_in_as_plain_member
      get '/rag.json', params: { token: 'nope' }

      assert_response :unauthorized
      assert_empty response.body
    end
  end

  test 'a wrong header is not rescued by a correct query token' do
    with_rag_token do
      get '/rag.json', params: { token: RAG_TEST_TOKEN }, headers: { 'Authorization' => 'Bearer something-else' }

      assert_response :unauthorized
    end
  end

  test 'no token still requires a session when the secret is configured' do
    with_rag_token do
      get '/rag.json'

      assert_redirected_to login_path
    end
  end

  test 'a presented token is refused when the secret is unset' do
    get '/rag.json', params: { token: RAG_TEST_TOKEN }

    assert_response :unauthorized
  end

  test 'the metrics secret is not accepted here and this secret is not accepted there' do
    with_metrics_token('metrics-secret') do
      with_rag_token('rag-secret') do
        get '/rag.json', headers: { 'Authorization' => 'Bearer metrics-secret' }
        assert_response :unauthorized

        get metrics_path, headers: { 'Authorization' => 'Bearer rag-secret' }
        assert_response :unauthorized

        get metrics_path, params: { token: 'rag-secret' }
        assert_response :unauthorized
      end
    end
  end

  test 'the vocabulary token does not sign in or open anything else' do
    with_rag_token do
      get '/rag.json', params: { token: RAG_TEST_TOKEN }
      assert_response :success
      assert_nil session[:user_id]

      get '/rag.json'
      assert_redirected_to login_path

      get settings_path, params: { token: RAG_TEST_TOKEN }, headers: rag_headers
      assert_redirected_to login_path

      get api_users_search_path, params: { q: 'ada', token: RAG_TEST_TOKEN }, headers: rag_headers
      assert_redirected_to login_path

      get '/api/v1/me', headers: rag_headers
      assert_response :unauthorized
      assert_equal 'invalid_token', response.parsed_body.dig('error', 'code')
    end
  end

  test 'token guesses are rate limited per address' do
    with_rag_token do
      RagController::RATE_LIMIT.times { get '/rag.json', params: { token: 'nope' } }
      get '/rag.json', params: { token: RAG_TEST_TOKEN }

      assert_response :too_many_requests
    end
  end
end
