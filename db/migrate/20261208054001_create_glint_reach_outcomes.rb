class CreateGlintReachOutcomes < ActiveRecord::Migration[7.2]
  def change
    create_table :glint_reach_outcomes do |t|
      t.bigint :account_id, null: false
      t.bigint :campaign_id, null: false
      t.bigint :conversation_id
      t.bigint :attribution_id
      t.bigint :recorded_by_id, null: false
      t.integer :kind, null: false
      t.string :notes, limit: 1000
      t.datetime :occurred_at, null: false
      t.string :external_event_id
      t.timestamps
    end

    add_indexes_and_keys
  end

  private

  def add_indexes_and_keys
    add_index :glint_reach_outcomes, [:account_id, :occurred_at]
    add_index :glint_reach_outcomes, [:campaign_id, :kind]
    add_index :glint_reach_outcomes, [:account_id, :external_event_id],
              unique: true, where: 'external_event_id IS NOT NULL', name: 'index_glint_reach_outcomes_unique_external_event'
    add_foreign_key :glint_reach_outcomes, :accounts, column: :account_id, on_delete: :cascade
    add_foreign_key :glint_reach_outcomes, :glint_reach_campaigns, column: :campaign_id, on_delete: :cascade
    add_foreign_key :glint_reach_outcomes, :conversations, column: :conversation_id, on_delete: :nullify
    add_foreign_key :glint_reach_outcomes, :glint_reach_attributions, column: :attribution_id, on_delete: :nullify
  end
end
