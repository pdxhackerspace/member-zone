# A paused training keeps its record but stops conferring access: the member drops out of
# trained-in Authentik groups and off access controllers that require the topic until a
# trainer, a steward of the parent topic, or an admin resumes it.
class AddPauseToTrainings < ActiveRecord::Migration[8.1]
  def change
    change_table :trainings, bulk: true do |t|
      t.datetime :paused_at
      t.text :paused_reason
      t.references :paused_by, foreign_key: { to_table: :users, on_delete: :nullify }
      t.index %i[training_topic_id paused_at]
    end
  end
end
