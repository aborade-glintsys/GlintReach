# Instagram Business comment ingestion and reply adapter (Meta Graph API).
# Requires instagram_manage_comments scope.
class GlintReach::Ingestion::Providers::Instagram < GlintReach::Ingestion::Providers::MetaBase
  def required_read_scopes = %w[instagram_manage_comments].freeze
  def required_reply_scopes = %w[instagram_manage_comments].freeze

  def fetch_interactions(publication:, social_account:, since: nil)
    return [] unless fetchable?(publication, social_account)

    response = http_client.get(
      "/#{API_VERSION}/#{CGI.escape(publication.external_post_id)}/comments",
      { fields: 'id,text,username,timestamp,from{id,username}', access_token: social_account.access_token }
    )
    return [] unless response.success?

    Array(parse_json(response.body)['data']).filter_map { |row| build_interaction(row, publication.external_post_id, since) }.select(&:valid?)
  rescue Faraday::Error, Timeout::Error => e
    Rails.logger.warn("[GlintReach] instagram_fetch_interactions_error pub=#{publication.id} error=#{e.class}")
    []
  end

  def parse_webhook(payload:)
    changes = Array(payload['entry']).flat_map { |entry| Array(entry['changes']) }
    changes.filter_map { |change| build_webhook_interaction(change) }.select(&:valid?)
  end

  def send_reply(social_account:, external_post_id:, body:, parent_external_id: nil)
    target = parent_external_id.presence || external_post_id
    return nil unless replyable?(target, social_account, body)

    response = http_client.post("/#{API_VERSION}/#{CGI.escape(target)}/replies") do |req|
      req.headers['Content-Type'] = 'application/json'
      req.body = JSON.generate(message: body.to_s, access_token: social_account.access_token)
    end
    response.success? ? parse_json(response.body)['id'].presence : nil
  rescue Faraday::Error, Timeout::Error => e
    Rails.logger.warn("[GlintReach] instagram_send_reply_error target=#{target} error=#{e.class}")
    nil
  end

  private

  def fetchable?(publication, social_account)
    publication.external_post_id.present? && social_account&.access_token.present?
  end

  def replyable?(target, social_account, body)
    target.present? && social_account&.access_token.present? && body.present?
  end

  def build_interaction(row, external_post_id, since)
    return nil unless row.is_a?(Hash)

    occurred_at = parse_time(row['timestamp'])
    return nil if stale_interaction?(occurred_at, since)

    author_id = row.dig('from', 'id').presence || row['username']
    GlintReach::Ingestion::Interaction.new(
      provider: 'instagram', external_id: row['id'], external_post_id: external_post_id,
      author_external_id: author_id, author_name: row['username'].presence || 'Instagram user',
      body: row['text'], occurred_at: occurred_at || Time.current, kind: :comment
    )
  end

  def build_webhook_interaction(change)
    val = change.is_a?(Hash) && change['field'] == 'comments' ? change['value'] : nil
    return nil unless val.is_a?(Hash) && val['id'].present?

    GlintReach::Ingestion::Interaction.new(
      provider: 'instagram', external_id: val['id'], external_post_id: val.dig('media', 'id'),
      parent_external_id: val['parent_id'], author_external_id: val.dig('from', 'id') || val.dig('from', 'username'),
      author_name: val.dig('from', 'username') || 'Instagram user', body: val['text'],
      occurred_at: Time.current, kind: :comment
    )
  end
end
