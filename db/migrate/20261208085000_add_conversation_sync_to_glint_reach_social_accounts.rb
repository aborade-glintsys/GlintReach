class AddConversationSyncToGlintReachSocialAccounts < ActiveRecord::Migration[7.2]
  disable_ddl_transaction!

  def change
    add_column :glint_reach_social_accounts, :inbox_id, :bigint
    add_column :glint_reach_social_accounts, :conversation_sync_enabled, :boolean, default: false, null: false
    add_column :glint_reach_social_accounts, :last_interaction_synced_at, :datetime
    add_column :glint_reach_publications, :last_interaction_synced_at, :datetime

    add_index :glint_reach_social_accounts, :inbox_id, algorithm: :concurrently
    add_foreign_key :glint_reach_social_accounts, :inboxes, column: :inbox_id, on_delete: :nullify
  end
end
