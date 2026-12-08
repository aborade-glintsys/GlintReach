# Daily job that captures one metric snapshot per published publication per UTC day.
# Upserts by (publication_id, bucket_date), so duplicate runs never create duplicate snapshots.
class GlintReach::SyncMetricsJob < ApplicationJob
  queue_as :scheduled_jobs

  def perform(bucket_date: Time.current.utc.to_date, provider_override: nil)
    GlintReach::Publication.published.includes(:social_account).find_each do |publication|
      next unless publication.account.feature_enabled?(:glint_reach)
      next if publication.social_account && (!publication.social_account.connected? || publication.social_account.token_expired?)

      adapter = provider_override || GlintReach::Metrics::Providers.build(publication.provider)
      result = adapter.fetch_publication_metrics(publication: publication, social_account: publication.social_account)
      GlintReach::MetricSnapshot.upsert_daily!(publication: publication, bucket_date: bucket_date, result: result)
    end
  end
end
