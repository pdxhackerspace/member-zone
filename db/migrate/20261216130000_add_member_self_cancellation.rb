class AddMemberSelfCancellation < ActiveRecord::Migration[8.1]
  def up
    TextFragment.ensure_exists!(
      key: 'membership_self_cancellation',
      title: 'Membership self-cancellation',
      content: Membership::CancellationNoticeCopy.fragment_html
    )
    Membership::CancellationNoticeCopy.append_to_payment_reminder!
  end

  def down
    html = "\n#{Membership::CancellationNoticeCopy.email_html}"
    text = "\n#{Membership::CancellationNoticeCopy.email_text}"
    template = EmailTemplate.find_by(key: 'payment_past_due')
    if template
      template.update!(
        body_html: template.body_html.sub(html, ''),
        body_text: template.body_text.sub(text, '')
      )
    end
    TextFragment.where(key: 'membership_self_cancellation').delete_all
  end
end
