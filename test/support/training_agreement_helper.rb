module TrainingAgreementHelper
  def agreement_user(name, admin: false)
    User.create!(
      authentik_id: "agreement-#{SecureRandom.hex(8)}",
      full_name: name,
      username: "ag#{SecureRandom.hex(6)}",
      is_admin: admin
    )
  end

  def agreement_topics
    suffix = SecureRandom.hex(4)
    root = TrainingTopic.create!(name: "Root #{suffix}", offered_to_members: true)
    child = TrainingTopic.create!(name: "Child #{suffix}", parent: root, offered_to_members: true)
    grandchild = TrainingTopic.create!(name: "Grandchild #{suffix}", parent: child, offered_to_members: true)
    other = TrainingTopic.create!(name: "Other #{suffix}", offered_to_members: true)
    { root: root, child: child, grandchild: grandchild, other: other }
  end

  def train_on(user, topic)
    Training.create!(trainee: user, training_topic: topic, trained_at: Time.current)
  end

  def make_trainer(user, topic)
    TrainerCapability.create!(user: user, training_topic: topic)
  end

  # Publishing requires an item, so a published agreement is drafted, given a line, then published.
  def build_agreement(topic, status: 'draft', body: '<p>Wear goggles.</p>', **attrs)
    agreement = TrainingAgreement.create!(attrs.merge(training_topic: topic))
    section = agreement.sections.create!(position: 0)
    item = section.items.create!(body_html: body, position: 0)
    agreement.update!(status: status) unless status == 'draft'
    [agreement.reload, section, item.reload]
  end
end
