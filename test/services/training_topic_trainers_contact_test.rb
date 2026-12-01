require 'test_helper'

class TrainingTopicTrainersContactTest < ActiveSupport::TestCase
  setup do
    @topic = TrainingTopic.create!(name: 'Lathe', offered_to_members: true)
    @member = users(:three)
    @trainer = users(:one)
    @other_trainer = users(:two)
    TrainerCapability.create!(user: @trainer, training_topic: @topic)
    TrainerCapability.create!(user: @other_trainer, training_topic: @topic)
  end

  test 'sends one message to each active trainer' do
    assert_difference 'Message.count', 2 do
      result = deliver(sender: @member)

      assert_nil result.error
      assert_equal 2, result.sent_count
    end

    assert_equal [@trainer.id, @other_trainer.id].sort, Message.where(sender: @member).pluck(:recipient_id).sort
  end

  test 'needs no opt-in on the topic' do
    assert_not @topic.trained_members_contactable?
    assert_nil deliver(sender: @member).error
  end

  test 'leaves out the sender and inactive trainers' do
    @other_trainer.update_columns(active: false)

    assert_no_difference 'Message.count' do
      result = deliver(sender: @trainer)

      assert_match(/no trainers/, result.error)
    end
  end

  test 'refuses a blank or oversized message' do
    assert_match(/required/, deliver(sender: @member, subject: ' ', body: '').error)
    assert_match(/too long/, deliver(sender: @member, body: 'a' * (TrainingTopicContact::MAX_BODY + 1)).error)
  end

  test 'groups active trainers by topic' do
    @other_trainer.update_columns(active: false)

    assert_equal({ @topic.id => [@trainer] }, TrainingTopicTrainersContact.active_trainers_by_topic([@topic.id]))
  end

  private

  def deliver(sender:, subject: 'Lathe question', body: 'Which chuck should I use?')
    TrainingTopicTrainersContact.new(topic: @topic, sender: sender, subject: subject, body: body).deliver
  end
end
