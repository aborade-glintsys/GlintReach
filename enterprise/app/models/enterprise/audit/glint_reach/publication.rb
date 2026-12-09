module Enterprise::Audit::GlintReach::Publication
  extend ActiveSupport::Concern

  included do
    audited associated_with: :account
  end
end
