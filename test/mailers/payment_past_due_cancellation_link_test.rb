require 'test_helper'

class PaymentPastDueCancellationLinkTest < ActionMailer::TestCase
  test 'the queued reminder renders a working cancellation link' do
    user = users(:one)
    attrs = EmailTemplate::DEFAULT_TEMPLATES.fetch('payment_past_due')
    EmailTemplate.create!(key: 'payment_past_due', **attrs.slice(:name, :description, :subject, :body_html, :body_text))

    record = QueuedMail.enqueue(:payment_past_due, user, reason: 'Dues overdue', days_overdue: 4)

    assert_includes record.body_html, 'Shopify'
    assert_includes record.body_html, '/membership/cancel/'
    assert_includes record.body_text, 'does not cancel your payments'
    assert_not_includes record.body_html, '{{cancel_membership_url}}'
  end

  test 'the fallback views include the same explanation' do
    mail = MemberMailer.payment_past_due(users(:one), days_overdue: 4)
    html = mail.html_part.body.decoded
    text = mail.text_part.body.decoded

    assert_match 'Shopify', html
    assert_match '/membership/cancel/', html
    assert_match 'does not cancel your payments', text
  end
end
