require 'test_helper'

module Membership
  class CancellationNoticeCopyTest < ActiveSupport::TestCase
    test 'the past-due reminder gains the cancellation link once' do
      template = EmailTemplate.create!(
        key: 'payment_past_due', name: 'Payment Past Due', subject: 'Payment reminder',
        body_html: '<p>Please pay.</p>', body_text: 'Please pay.'
      )

      CancellationNoticeCopy.append_to_payment_reminder!
      CancellationNoticeCopy.append_to_payment_reminder!

      template.reload
      assert_equal 1, template.body_html.scan('{{cancel_membership_url}}').size
      assert_includes template.body_html, 'Shopify'
      assert_includes template.body_html, 'does not cancel your payments'
      assert_includes template.body_text, 'does not cancel your payments'
    end

    test 'a template that already has the link is left alone' do
      template = EmailTemplate.create!(
        key: 'payment_past_due', name: 'Payment Past Due', subject: 'Payment reminder',
        body_html: '<p><a href="{{cancel_membership_url}}">Cancel</a></p>',
        body_text: 'Cancel: {{cancel_membership_url}}'
      )

      CancellationNoticeCopy.append_to_payment_reminder!

      assert_equal '<p><a href="{{cancel_membership_url}}">Cancel</a></p>', template.reload.body_html
    end

    test 'the default reminder includes the same link' do
      html = EmailTemplate::DEFAULT_TEMPLATES.fetch('payment_past_due').fetch(:body_html)
      text = EmailTemplate::DEFAULT_TEMPLATES.fetch('payment_past_due').fetch(:body_text)

      assert_includes html, '{{cancel_membership_url}}'
      assert_includes html, 'Shopify'
      assert_includes text, "I've cancelled my membership: {{cancel_membership_url}}"
    end
  end
end
