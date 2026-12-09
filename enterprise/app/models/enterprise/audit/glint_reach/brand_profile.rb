module Enterprise::Audit::GlintReach::BrandProfile
  extend ActiveSupport::Concern

  included do
    audited associated_with: :account, except: [:attribution_webhook_secret]
  end
end
