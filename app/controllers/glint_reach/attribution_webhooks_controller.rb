# Verified inbound attribution webhook (POST /glint_reach/webhooks/attribution/:account_id).
# Requires HMAC-SHA256 signature + +/- 5 min timestamp window + external_event_id deduplication.
class GlintReach::AttributionWebhooksController < ActionController::API
  def create
    @account = Account.find_by(id: params[:account_id])
    return render(json: { error: 'Unauthorized' }, status: :unauthorized) unless valid_request?

    process_event
  end

  private

  def valid_request?
    return false unless @account&.feature_enabled?(:glint_reach)

    @raw_body = request.raw_post
    GlintReach::Attribution::WebhookVerifier.valid?(
      account: @account, raw_body: @raw_body,
      timestamp: request.headers['X-GlintReach-Timestamp'],
      signature: request.headers['X-GlintReach-Signature']
    )
  end

  def process_event
    payload = JSON.parse(@raw_body)
    event_id = payload['external_event_id'].to_s.strip
    return render(json: { error: 'external_event_id is required' }, status: :unprocessable_entity) if event_id.blank?
    return render(json: { status: 'duplicate' }, status: :ok) if duplicate_event?(event_id)

    record = build_attribution(payload, event_id)
    return if performed?

    render json: { status: 'attributed', attribution_id: record.id }, status: :created
  rescue JSON::ParserError
    render json: { error: 'Invalid JSON payload' }, status: :bad_request
  end

  def duplicate_event?(event_id)
    GlintReach::Attribution.exists?(account_id: @account.id, external_event_id: event_id)
  end

  def build_attribution(payload, event_id)
    conversation = @account.conversations.find_by(display_id: payload['conversation_display_id'])
    return render(json: { error: 'Conversation not found' }, status: :not_found) unless conversation

    existing = GlintReach::Attribution.find_by(conversation_id: conversation.id)
    return render(json: { status: 'already_attributed', attribution_id: existing.id }, status: :ok) if existing

    target = resolve_target(payload)
    return render(json: { error: 'Campaign or tracking link not found' }, status: :not_found) unless target

    create_record(conversation, target, payload, event_id)
  end

  def resolve_target(payload)
    if payload['tracking_token'].present?
      link = GlintReach::TrackingLink.find_by(account_id: @account.id, token: payload['tracking_token'].to_s)
      if link
        return { campaign: link.campaign, tracking_link: link, content_variant_id: link.content_variant_id,
                 publication_id: link.publication_id }
      end
    end
    return nil if payload['campaign_id'].blank?

    campaign = @account.glint_reach_campaigns.find_by(id: payload['campaign_id'])
    campaign ? { campaign: campaign } : nil
  end

  def create_record(conversation, target, payload, event_id)
    GlintReach::Attribution.create!(
      account: @account, campaign: target[:campaign], tracking_link: target[:tracking_link],
      content_variant_id: target[:content_variant_id], publication_id: target[:publication_id],
      conversation: conversation, contact_id: conversation.contact_id,
      touch_model: :first_touch, source: :verified_webhook, confidence: :high,
      external_event_id: event_id,
      evidence: {
        'external_event_id' => event_id,
        'provider' => payload['provider'].to_s.strip.presence,
        'matched_at' => Time.current.utc.iso8601
      }.compact
    )
  end
end
