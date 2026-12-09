class CreateGlintReachAttributions < ActiveRecord::Migration[7.2]
  def change
    create_table :glint_reach_attributions do |t|
      link_columns(t)
      detail_columns(t)
      t.timestamps
    end

    add_indexes_and_keys
  end

  private

  def link_columns(table)
    table.bigint :account_id, null: false
    table.bigint :campaign_id, null: false
    table.bigint :content_variant_id
    table.bigint :publication_id
    table.bigint :tracking_link_id
    table.bigint :conversation_id, null: false
    table.bigint :contact_id
  end

  def detail_columns(table)
    table.integer :touch_model, null: false, default: 0
    table.integer :source, null: false
    table.integer :confidence, null: false
    table.string :external_event_id
    table.jsonb :evidence, null: false, default: {}
  end

  def add_indexes_and_keys
    # One primary first-touch attribution per conversation.
    add_index :glint_reach_attributions, :conversation_id, unique: true
    add_index :glint_reach_attributions, [:account_id, :campaign_id, :created_at],
              name: 'index_glint_reach_attributions_on_account_campaign_created'
    add_index :glint_reach_attributions, [:account_id, :external_event_id],
              unique: true, where: 'external_event_id IS NOT NULL',
              name: 'index_glint_reach_attributions_unique_external_event'
    add_foreign_key :glint_reach_attributions, :accounts, column: :account_id, on_delete: :cascade
    add_foreign_key :glint_reach_attributions, :glint_reach_campaigns, column: :campaign_id, on_delete: :cascade
    add_foreign_key :glint_reach_attributions, :conversations, column: :conversation_id, on_delete: :cascade
    add_foreign_key :glint_reach_attributions, :contacts, column: :contact_id, on_delete: :nullify
    add_foreign_key :glint_reach_attributions, :glint_reach_tracking_links, column: :tracking_link_id, on_delete: :nullify
  end
end
