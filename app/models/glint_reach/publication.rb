# One publishing lifecycle for an approved content variant (triggered by a schedule or a manual retry).
# Tracks attempts, sanitized provider metadata, external post ID and attempt history.
# Never marked `published` without a confirmed external_post_id from the provider.
class GlintReach::Publication < ApplicationRecord
  belongs_to :account
  belongs_to :campaign, class_name: 'GlintReach::Campaign'
  belongs_to :content_variant, class_name: 'GlintReach::ContentVariant'
  belongs_to :social_account, class_name: 'GlintReach::SocialAccount', optional: true
  belongs_to :schedule, class_name: 'GlintReach::Schedule', optional: true
  belongs_to :approval, class_name: 'GlintReach::Approval', optional: true
  belongs_to :requested_by, class_name: 'User', optional: true
  has_many :metric_snapshots, class_name: 'GlintReach::MetricSnapshot', dependent: :delete_all

  enum :status, { queued: 0, publishing: 1, published: 2, failed: 3, ambiguous: 4 }, validate: true

  validates :provider, presence: true
  validates :error_message, length: { maximum: 500 }
  validates :external_post_id, presence: true, if: :published?

  before_validation :derive_parents

  scope :recent, -> { order(id: :desc) }

  def record_attempt!(started_at:, outcome:, error_code: nil, error_message: nil, http_status: nil)
    entry = {
      'attempt' => attempts,
      'started_at' => started_at.utc.iso8601,
      'finished_at' => Time.current.utc.iso8601,
      'outcome' => outcome.to_s,
      'error_code' => error_code,
      'error_message' => error_message&.to_s&.truncate(500),
      'http_status' => http_status
    }.compact
    self.attempt_history = Array(attempt_history) + [entry]
  end

  private

  def derive_parents
    return unless content_variant

    self.campaign_id ||= content_variant.content_item.campaign_id
    self.account_id ||= content_variant.account_id
    self.provider ||= content_variant.platform
  end
end

GlintReach::Publication.include_mod_with('Audit::GlintReach::Publication')
