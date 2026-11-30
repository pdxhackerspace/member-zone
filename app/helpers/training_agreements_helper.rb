module TrainingAgreementsHelper
  def training_agreement_access_for(user)
    @training_agreement_access ||= {}
    @training_agreement_access[user&.id] ||= TrainingAgreements::Access.new(user)
  end

  def visible_agreement_topic_ids(topics, user: current_user)
    training_agreement_access_for(user).visible_topic_ids(topics.map(&:id))
  end

  def agreement_item_html(item)
    sanitize(item.body_html, tags: TrainingAgreements::Html::ALLOWED_TAGS,
                             attributes: TrainingAgreements::Html::ALLOWED_ATTRIBUTES)
  end

  def agreement_profile_label(agreement, topic)
    name = agreement.training_topic_id == topic.id ? 'Agreement' : "#{agreement.training_topic.name} agreement"
    return name if agreement.published?

    "#{name} · #{agreement.status.humanize}"
  end

  def agreement_enforcement_note(agreement)
    return 'Informational. Checking items is optional and does not gate this topic.' unless agreement.required?
    return unpublished_required_note unless agreement.published?

    date = agreement.enforcement_begins_on
    return "Required. Enforcement starts #{date.strftime('%b %-d, %Y')}." if date

    enforcement_off_note
  end

  private

  def unpublished_required_note
    return enforcement_off_note unless MembershipSetting.instance.training_agreement_enforcement_enabled?

    'Required. Not enforced until this agreement is published. Grace starts the day it is published.'
  end

  def enforcement_off_note
    'Required. Not enforced until an admin turns enforcement on. The grace period starts that day.'
  end
end
