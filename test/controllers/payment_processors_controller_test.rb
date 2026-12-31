require 'test_helper'

class PaymentProcessorsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @original_local_auth_enabled = Rails.application.config.x.local_auth.enabled
    Rails.application.config.x.local_auth.enabled = true
    sign_in_as_admin
    @processor = PaymentProcessor.for('recharge')
  end

  teardown do
    Rails.application.config.x.local_auth.enabled = @original_local_auth_enabled
  end

  test 'shows the last stored webhook health check' do
    @processor.update!(webhook_health: {
                         'ok' => false,
                         'missing_topics' => ['charge/paid'],
                         'checked_at' => Time.current.iso8601
                       })

    get payment_processor_path(@processor)

    assert_response :success
    assert_match 'Webhook registration needs attention', response.body
    assert_match 'charge/paid', response.body
  end
end
