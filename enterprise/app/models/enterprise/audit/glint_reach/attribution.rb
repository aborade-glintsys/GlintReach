module Enterprise::Audit::GlintReach::Attribution
  extend ActiveSupport::Concern

  included do
    audited associated_with: :account
  end
end
