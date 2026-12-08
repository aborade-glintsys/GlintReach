class AddAttributionWebhookSecretToGlintReachBrandProfiles < ActiveRecord::Migration[7.2]
  def change
    add_column :glint_reach_brand_profiles, :attribution_webhook_secret, :text
  end
end
