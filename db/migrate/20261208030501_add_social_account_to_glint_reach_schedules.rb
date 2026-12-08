class AddSocialAccountToGlintReachSchedules < ActiveRecord::Migration[7.2]
  def change
    add_column :glint_reach_schedules, :social_account_id, :bigint
    add_index :glint_reach_schedules, :social_account_id
    add_foreign_key :glint_reach_schedules, :glint_reach_social_accounts, column: :social_account_id, on_delete: :nullify
  end
end
