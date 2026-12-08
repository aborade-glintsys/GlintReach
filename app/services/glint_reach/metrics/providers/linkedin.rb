# LinkedIn metrics adapter. Self-serve "Share on LinkedIn" (w_member_social) does NOT grant
# r_member_postAnalytics, so provider-reported impressions/reactions/comments/shares are honestly
# reported as unavailable until restricted analytics access is approved.
class GlintReach::Metrics::Providers::Linkedin < GlintReach::Metrics::Providers::Base
  UNAVAILABLE_NOTE = 'LinkedIn self-serve Share on LinkedIn apps do not include post analytics scopes; ' \
                     'provider metrics are unavailable.'.freeze

  def key = 'linkedin'
  def supported_metrics = []

  def fetch_publication_metrics(publication:, social_account:)
    _ = [publication, social_account]
    GlintReach::Metrics::SnapshotResult.new(availability: :unavailable, metrics: {}, source_note: UNAVAILABLE_NOTE)
  end
end
