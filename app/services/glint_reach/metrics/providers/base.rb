# Provider-neutral contract for retrieving post-level social metrics.
class GlintReach::Metrics::Providers::Base
  def key = raise(NotImplementedError)
  def supported_metrics = []

  def fetch_publication_metrics(publication:, social_account:)
    _ = [publication, social_account]
    GlintReach::Metrics::SnapshotResult.new(
      availability: :unavailable, metrics: {}, source_note: 'Provider metrics adapter not implemented.'
    )
  end
end
