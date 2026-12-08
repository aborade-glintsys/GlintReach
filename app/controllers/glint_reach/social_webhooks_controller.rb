# Public webhook receiver for real-time social provider interaction notifications (comments/DMs).
# Verifies the provider's HMAC signature before parsing or ingesting any event.
class GlintReach::SocialWebhooksController < ActionController::API
  def create
    provider = params[:provider].to_s
    adapter = GlintReach::Ingestion::Providers.build(provider)
    return render json: { error: 'Unsupported provider' }, status: :not_found unless adapter.supported?

    raw_body = request.raw_post
    return render json: { error: 'Invalid webhook signature' }, status: :unauthorized unless adapter.verify_webhook(
      headers: request.headers, raw_body: raw_body
    )

    payload = parse_payload(raw_body)
    return render json: { error: 'Invalid JSON payload' }, status: :bad_request if payload.nil?

    interactions = adapter.parse_webhook(payload: payload)
    ingested = ingest_interactions(provider, interactions)
    render json: { received: interactions.size, ingested: ingested }, status: :ok
  end

  private

  def parse_payload(raw_body)
    JSON.parse(raw_body.to_s)
  rescue JSON::ParserError
    nil
  end

  def ingest_interactions(provider, interactions)
    interactions.sum { |interaction| ingest_for_interaction(provider, interaction) }
  end

  def ingest_for_interaction(provider, interaction)
    return 0 if interaction.external_post_id.blank?

    matching_publications(provider, interaction.external_post_id).count do |publication|
      ingest_for_publication(publication, interaction)
    end
  end

  def ingest_for_publication(publication, interaction)
    social_account = publication.social_account
    return false unless publication.account&.feature_enabled?(:glint_reach)
    return false unless social_account&.conversation_sync_enabled? && social_account.inbox.present?

    GlintReach::Ingestion::MessageBuilder.ingest(
      social_account: social_account, interaction: interaction, publication: publication
    ).present?
  end

  def matching_publications(provider, external_post_id)
    GlintReach::Publication.published
                           .includes(:account, :campaign, social_account: :inbox)
                           .where(provider: provider, external_post_id: external_post_id)
  end
end
