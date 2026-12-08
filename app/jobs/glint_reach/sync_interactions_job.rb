# Scheduled job that pulls new social comments/interactions for published GlintReach posts
# into the linked Chatwoot inbox. Safely skips accounts without conversation_sync_enabled,
# missing required provider scopes, or expired/revoked credentials.
class GlintReach::SyncInteractionsJob < ApplicationJob
  queue_as :scheduled_jobs

  DEFAULT_LOOKBACK_DAYS = 30

  def perform(social_account_id: nil, lookback_days: DEFAULT_LOOKBACK_DAYS, provider_override: nil)
    scope = GlintReach::Publication.published
                                   .where('published_at >= ? OR published_at IS NULL', lookback_days.days.ago)
                                   .includes(:account, :campaign, social_account: :inbox)
    scope = scope.where(social_account_id: social_account_id) if social_account_id.present?

    scope.find_each do |publication|
      sync_publication(publication, provider_override)
    end
  end

  private

  def sync_publication(publication, provider_override)
    account = publication.account
    social_account = publication.social_account
    return unless account&.feature_enabled?(:glint_reach)
    return unless eligible_social_account?(social_account, provider_override)

    adapter = provider_override || social_account.ingestion_adapter
    sync_time = Time.current
    interactions = adapter.fetch_interactions(
      publication: publication, social_account: social_account, since: publication.last_interaction_synced_at
    )

    Array(interactions).each do |interaction|
      GlintReach::Ingestion::MessageBuilder.ingest(
        social_account: social_account, interaction: interaction, publication: publication
      )
    end

    publication.update_column(:last_interaction_synced_at, sync_time) # rubocop:disable Rails/SkipsModelValidations
    social_account.update_column(:last_interaction_synced_at, sync_time) # rubocop:disable Rails/SkipsModelValidations
  end

  def eligible_social_account?(social_account, provider_override)
    return false unless social_account&.connected? && !social_account.token_expired?
    return false unless social_account.conversation_sync_enabled? && social_account.inbox_id.present?

    provider_override.present? || social_account.ingestion_ready?
  end
end
