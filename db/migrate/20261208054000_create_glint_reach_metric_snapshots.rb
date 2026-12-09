class CreateGlintReachMetricSnapshots < ActiveRecord::Migration[7.2]
  def change
    create_table :glint_reach_metric_snapshots do |t|
      t.bigint :account_id, null: false
      t.bigint :campaign_id, null: false
      t.bigint :publication_id, null: false
      t.bigint :social_account_id
      t.string :provider, null: false
      t.date :bucket_date, null: false
      t.datetime :captured_at, null: false
      t.integer :availability, null: false, default: 2
      # Only confirmed provider metrics are stored (impressions, reach, reactions, comments, shares, clicks).
      t.jsonb :metrics, null: false, default: {}
      t.string :source_note, limit: 500
      t.timestamps
    end

    add_indexes_and_keys
  end

  private

  def add_indexes_and_keys
    add_index :glint_reach_metric_snapshots, [:publication_id, :bucket_date],
              unique: true, name: 'index_glint_reach_metric_snapshots_unique_daily'
    add_index :glint_reach_metric_snapshots, [:account_id, :bucket_date]
    add_index :glint_reach_metric_snapshots, [:campaign_id, :bucket_date]
    add_foreign_key :glint_reach_metric_snapshots, :accounts, column: :account_id, on_delete: :cascade
    add_foreign_key :glint_reach_metric_snapshots, :glint_reach_campaigns, column: :campaign_id, on_delete: :cascade
    add_foreign_key :glint_reach_metric_snapshots, :glint_reach_publications, column: :publication_id, on_delete: :cascade
    add_foreign_key :glint_reach_metric_snapshots, :glint_reach_social_accounts, column: :social_account_id, on_delete: :nullify
  end
end
