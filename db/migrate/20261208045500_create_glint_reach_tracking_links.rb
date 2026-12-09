class CreateGlintReachTrackingLinks < ActiveRecord::Migration[7.2]
  def change
    create_table :glint_reach_tracking_links do |t|
      t.bigint :account_id, null: false
      t.bigint :campaign_id, null: false
      t.bigint :content_variant_id
      t.bigint :publication_id
      t.bigint :created_by_id, null: false
      t.string :token, null: false
      t.string :destination_url, limit: 2048, null: false
      t.string :utm_source
      t.string :utm_medium
      t.string :utm_campaign
      t.string :utm_content
      t.integer :click_count, null: false, default: 0
      t.timestamps
    end

    add_indexes_and_keys
  end

  private

  def add_indexes_and_keys
    add_index :glint_reach_tracking_links, :token, unique: true
    add_index :glint_reach_tracking_links, [:account_id, :campaign_id]
    add_index :glint_reach_tracking_links, [:account_id, :utm_campaign]
    add_foreign_key :glint_reach_tracking_links, :accounts, column: :account_id, on_delete: :cascade
    add_foreign_key :glint_reach_tracking_links, :glint_reach_campaigns, column: :campaign_id, on_delete: :cascade
    add_foreign_key :glint_reach_tracking_links, :glint_reach_content_variants, column: :content_variant_id, on_delete: :nullify
    add_foreign_key :glint_reach_tracking_links, :glint_reach_publications, column: :publication_id, on_delete: :nullify
  end
end
