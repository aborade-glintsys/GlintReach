class CreateGlintReachPublications < ActiveRecord::Migration[7.2]
  def change
    create_table :glint_reach_publications do |t|
      link_columns(t)
      outcome_columns(t)
      t.timestamps
    end

    add_indexes_and_keys
  end

  private

  def link_columns(table)
    table.bigint :account_id, null: false
    table.bigint :campaign_id, null: false
    table.bigint :content_variant_id, null: false
    table.bigint :social_account_id
    table.bigint :schedule_id
    table.bigint :approval_id
    table.bigint :requested_by_id
    table.string :provider, null: false
    table.integer :status, null: false, default: 0
    table.integer :attempts, null: false, default: 0
  end

  def outcome_columns(table)
    table.string :external_post_id
    table.string :external_post_url
    # Sanitized provider metadata (status, request id, image URN) and per-attempt history.
    table.jsonb :provider_metadata, null: false, default: {}
    table.jsonb :attempt_history, null: false, default: []
    table.string :error_code
    table.string :error_message, limit: 500
    table.datetime :last_attempt_at
    table.datetime :published_at
  end

  def add_indexes_and_keys
    add_index :glint_reach_publications, [:account_id, :created_at]
    add_index :glint_reach_publications, [:content_variant_id, :id]
    add_index :glint_reach_publications, :schedule_id,
              unique: true, where: 'schedule_id IS NOT NULL', name: 'index_glint_reach_publications_unique_schedule'
    add_index :glint_reach_publications, :content_variant_id,
              unique: true, where: 'status = 2', name: 'index_glint_reach_publications_one_published_per_variant'
    add_foreign_key :glint_reach_publications, :glint_reach_campaigns, column: :campaign_id, on_delete: :cascade
    add_foreign_key :glint_reach_publications, :glint_reach_content_variants, column: :content_variant_id, on_delete: :cascade
    add_foreign_key :glint_reach_publications, :glint_reach_social_accounts, column: :social_account_id, on_delete: :nullify
    add_foreign_key :glint_reach_publications, :glint_reach_schedules, column: :schedule_id, on_delete: :nullify
    add_foreign_key :glint_reach_publications, :glint_reach_approvals, column: :approval_id, on_delete: :nullify
  end
end
