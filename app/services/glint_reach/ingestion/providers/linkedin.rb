# LinkedIn Organization social comment ingestion and reply adapter.
# Requires LinkedIn Community Management API approval:
#   - Read comments: r_organization_social
#   - Post replies:  w_organization_social
#   - Webhooks:      GLINT_REACH_LINKEDIN_WEBHOOK_SECRET (X-LI-Signature HMAC-SHA256)
class GlintReach::Ingestion::Providers::Linkedin < GlintReach::Ingestion::Providers::Base
  API_BASE = 'https://api.linkedin.com'.freeze
  LINKEDIN_VERSION = ENV.fetch('GLINT_REACH_LINKEDIN_API_VERSION', '202504')
  OPEN_TIMEOUT = 5
  READ_TIMEOUT = 15

  def supported?
    true
  end

  def reply_supported?
    true
  end

  def required_read_scopes
    %w[r_organization_social].freeze
  end

  def required_reply_scopes
    %w[w_organization_social].freeze
  end

  def webhook_secret
    ENV['GLINT_REACH_LINKEDIN_WEBHOOK_SECRET'].presence
  end

  def verify_webhook(headers:, raw_body:, secret: webhook_secret)
    return false if secret.blank? || raw_body.nil?

    provided = headers['X-LI-Signature'] || headers['x-li-signature']
    return false if provided.blank?

    provided_hex = provided.to_s.sub(/\Ahmacsha256=/i, '').strip
    expected_hex = OpenSSL::HMAC.hexdigest('SHA256', secret.to_s, raw_body.to_s)
    ActiveSupport::SecurityUtils.secure_compare(expected_hex, provided_hex)
  end

  def parse_webhook(payload:)
    events = payload.is_a?(Array) ? payload : [payload].compact
    events.filter_map { |event| build_webhook_interaction(event) }.select(&:valid?)
  end

  def fetch_interactions(publication:, social_account:, since: nil)
    return [] unless fetchable?(publication, social_account)

    response = http_client(social_account.access_token).get(comments_path(publication.external_post_id))
    return handle_error_response(response, social_account) unless response.success?

    extract_comments(response.body, publication.external_post_id, since)
  rescue Faraday::Error, Timeout::Error => e
    Rails.logger.warn("[GlintReach] linkedin_fetch_interactions_error pub=#{publication.id} error=#{e.class}")
    []
  end

  def send_reply(social_account:, external_post_id:, body:, parent_external_id: nil)
    return nil unless replyable?(social_account, external_post_id, body)

    payload = reply_payload(social_account, external_post_id, body, parent_external_id)
    response = http_client(social_account.access_token).post(comments_path(external_post_id), payload.to_json)
    return nil unless response.success?

    response.headers['x-restli-id'].presence || parse_json(response.body)['id'].presence
  rescue Faraday::Error, Timeout::Error => e
    Rails.logger.warn("[GlintReach] linkedin_send_reply_error post=#{external_post_id} error=#{e.class}")
    nil
  end

  private

  def fetchable?(publication, social_account)
    publication.external_post_id.present? && social_account&.access_token.present?
  end

  def replyable?(social_account, external_post_id, body)
    external_post_id.present? && social_account&.access_token.present? && body.present?
  end

  def comments_path(external_post_id)
    "/rest/socialActions/#{CGI.escape(external_post_id)}/comments"
  end

  def extract_comments(raw_body, external_post_id, since)
    elements = parse_json(raw_body)['elements']
    return [] unless elements.is_a?(Array)

    elements.filter_map { |el| build_comment_interaction(el, external_post_id, since) }.select(&:valid?)
  end

  def http_client(access_token)
    Faraday.new(url: API_BASE) do |f|
      f.options.open_timeout = OPEN_TIMEOUT
      f.options.timeout = READ_TIMEOUT
      f.headers['Authorization'] = "Bearer #{access_token}"
      f.headers['Content-Type'] = 'application/json'
      f.headers['Linkedin-Version'] = LINKEDIN_VERSION
      f.headers['X-Restli-Protocol-Version'] = '2.0.0'
    end
  end

  def reply_payload(social_account, external_post_id, body, parent_external_id)
    actor = social_account.provider_account_id
    actor_urn = actor.to_s.start_with?('urn:li:') ? actor : "urn:li:organization:#{actor}"
    payload = { actor: actor_urn, object: external_post_id, message: { text: body.to_s } }
    payload[:parentComment] = parent_external_id if parent_external_id.present?
    payload
  end

  def build_comment_interaction(element, external_post_id, since)
    return nil unless element.is_a?(Hash)

    occurred_at = parse_epoch_ms(element.dig('created', 'time'))
    return nil if stale_interaction?(occurred_at, since)

    GlintReach::Ingestion::Interaction.new(
      provider: 'linkedin', external_id: element['$URN'].presence || element['id'],
      external_post_id: external_post_id, parent_external_id: element['parentComment'],
      author_external_id: element['actor'], author_name: element['actorName'].presence || 'LinkedIn member',
      body: element.dig('message', 'text'), occurred_at: occurred_at || Time.current,
      kind: :comment, raw_metadata: { 'object' => element['object'] }.compact
    )
  end

  def stale_interaction?(occurred_at, since)
    since.present? && occurred_at.present? && occurred_at <= since
  end

  def build_webhook_interaction(event)
    return nil unless event.is_a?(Hash)

    comment = event['comment'].is_a?(Hash) ? event['comment'] : event
    post_id = comment['object'].presence || event['object'].presence || event['external_post_id']
    return nil if post_id.blank?

    build_comment_interaction(comment, post_id, nil)
  end

  def handle_error_response(response, social_account)
    Rails.logger.warn("[GlintReach] linkedin_comments_http_error account=#{social_account.id} status=#{response.status}")
    []
  end

  def parse_epoch_ms(value)
    return nil if value.blank?

    Time.zone.at(value.to_i / 1000.0)
  end

  def parse_json(raw)
    JSON.parse(raw.to_s)
  rescue JSON::ParserError
    {}
  end
end
