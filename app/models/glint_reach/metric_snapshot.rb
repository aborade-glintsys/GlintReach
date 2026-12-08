# Daily timestamped social-metric snapshot for one published GlintReach::Publication.
# Keys in `metrics` are stored ONLY when confirmed by the provider; missing keys remain nil
# so reports distinguish "unavailable" from a confirmed zero.
class GlintReach::MetricSnapshot < ApplicationRecord
  METRIC_KEYS = %w[impressions reach reactions comments shares clicks].freeze

  belongs_to :account
  belongs_to :campaign, class_name: 'GlintReach::Campaign'
  belongs_to :publication, class_name: 'GlintReach::Publication'
  belongs_to :social_account, class_name: 'GlintReach::SocialAccount', optional: true

  enum :availability, { available: 0, partial: 1, unavailable: 2 }, validate: true

  validates :provider, :bucket_date, :captured_at, presence: true
  validates :bucket_date, uniqueness: { scope: :publication_id }
  validates :source_note, length: { maximum: 500 }

  before_validation :derive_parents

  def self.upsert_daily!(publication:, bucket_date:, result:)
    record = find_or_initialize_by(publication_id: publication.id, bucket_date: bucket_date)
    record.update!(
      publication: publication,
      account_id: publication.account_id,
      campaign_id: publication.campaign_id,
      social_account_id: publication.social_account_id,
      provider: publication.provider,
      captured_at: Time.current,
      availability: result.availability,
      metrics: result.metrics.stringify_keys.slice(*METRIC_KEYS).compact,
      source_note: result.source_note&.to_s&.truncate(500)
    )
    record
  end

  private

  def derive_parents
    return unless publication

    self.account_id ||= publication.account_id
    self.campaign_id ||= publication.campaign_id
    self.social_account_id ||= publication.social_account_id
    self.provider ||= publication.provider
  end
end
