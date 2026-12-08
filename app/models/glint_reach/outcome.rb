# Explicitly recorded business outcome (qualified lead, booked demo, or conversion) tied to a
# GlintReach campaign and optionally an attributed Chatwoot conversation. Never estimated.
class GlintReach::Outcome < ApplicationRecord
  belongs_to :account
  belongs_to :campaign, class_name: 'GlintReach::Campaign'
  belongs_to :conversation, optional: true
  belongs_to :attribution, class_name: 'GlintReach::Attribution', optional: true
  belongs_to :recorded_by, class_name: 'User'

  enum :kind, { qualified_lead: 0, demo_booked: 1, conversion: 2 }, validate: true

  validates :occurred_at, presence: true
  validates :notes, length: { maximum: 1_000 }
  validates :external_event_id, uniqueness: { scope: :account_id }, allow_nil: true
  validate :same_account_records

  before_validation :derive_defaults

  scope :recent, -> { order(occurred_at: :desc, id: :desc) }

  private

  def derive_defaults
    self.account_id ||= campaign&.account_id
    self.occurred_at ||= Time.current
    self.notes = notes.to_s.strip.presence
    self.attribution_id ||= GlintReach::Attribution.find_by(conversation_id: conversation_id)&.id if conversation_id
  end

  def same_account_records
    return unless account_id

    { campaign: campaign, conversation: conversation, attribution: attribution }.each do |attr, record|
      errors.add(attr, :invalid) if record && record.account_id != account_id
    end
  end
end

GlintReach::Outcome.include_mod_with('Audit::GlintReach::Outcome')
