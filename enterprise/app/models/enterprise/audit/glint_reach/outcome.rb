module Enterprise::Audit::GlintReach::Outcome
  extend ActiveSupport::Concern

  included do
    audited associated_with: :account
  end
end
