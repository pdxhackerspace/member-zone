# Catalog data for the "Ask trainers" button (TrainingCatalogController#contact_trainers):
# message every active trainer of a topic, separate from requesting training.
module TrainingCatalogTrainerContact
  extend ActiveSupport::Concern

  private

  # Active trainers per listed topic, leaving out the viewer, so a row offers
  # "Ask trainers" only when someone else would receive the message.
  def load_catalog_trainers(topics)
    @catalog_trainers = TrainingTopicTrainersContact.active_trainers_by_topic(topics.map(&:id))
                                                    .transform_values { |users| users - [catalog_viewer] }
                                                    .reject { |_topic_id, users| users.empty? }
  end

  # Active trainers of one topic other than the viewer, for the topic page's button.
  def load_topic_trainers_to_ask(topic)
    @trainers_to_ask = TrainingTopicTrainersContact.active_trainers_by_topic([topic.id])
                                                   .fetch(topic.id, []) - [catalog_viewer]
  end
end
