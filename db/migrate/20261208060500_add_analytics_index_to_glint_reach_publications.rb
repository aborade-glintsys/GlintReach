class AddAnalyticsIndexToGlintReachPublications < ActiveRecord::Migration[7.2]
  disable_ddl_transaction!

  def change
    add_index :glint_reach_publications, [:account_id, :status, :published_at],
              algorithm: :concurrently, if_not_exists: true,
              name: 'index_glint_reach_publications_on_account_status_published'
  end
end
