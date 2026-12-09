# Explicit, auditable link between a Chatwoot Conversation and the GlintReach Campaign that drove it.
# Uses a first-touch model per conversation (one primary attribution per conversation) and records
# the exact observable source, confidence level and sanitized evidence. Never guesses when absent.
class GlintReach::Attribution < ApplicationRecord
  belongs_to :account
  belongs_to :campaign, class_name: 'GlintReach::Campaign'
  belongs_to :content_variant, class_name: 'GlintReach::ContentVariant', optional: true
  belongs_to :publication, class_name: 'GlintReach::Publication', optional: true
  belongs_to :tracking_link, class_name: 'GlintReach::TrackingLink', optional: true
  belongs_to :conversation
  belongs_to :contact, optional: true

  enum :touch_model, { first_touch: 0 }, validate: true
  enum :source, { tracked_link: 0, referral_param: 1, utm_parameter: 2, verified_webhook: 3 }, validate: true
  enum :confidence, { high: 0, medium: 1 }, validate: true

  validates :conversation_id, uniqueness: true
  validates :external_event_id, uniqueness: { scope: :account_id }, allow_nil: true
  validate :same_account_records

  before_validation :derive_defaults

  scope :recent, -> { order(created_at: :desc, id: :desc) }

  private

  def derive_defaults
    self.account_id ||= campaign&.account_id
    self.contact_id ||= conversation&.contact_id
  end

  def same_account_records
    return unless account_id

    { campaign: campaign, conversation: conversation, tracking_link: tracking_link }.each do |attr, record|
      errors.add(attr, :invalid) if record && record.account_id != account_id
    end
  end
end

GlintReach::Attribution.include_mod_with('Audit::GlintReach::Attribution')
