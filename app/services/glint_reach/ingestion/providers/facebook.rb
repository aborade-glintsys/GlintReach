# Facebook Page comment ingestion and reply adapter (Meta Graph API).
# Requires pages_manage_engagement scope.
class GlintReach::Ingestion::Providers::Facebook < GlintReach::Ingestion::Providers::MetaBase
  def required_read_scopes = %w[pages_manage_engagement].freeze
  def required_reply_scopes = %w[pages_manage_engagement].freeze

  def fetch_interactions(publication:, social_account:, since: nil)
    return [] unless fetchable?(publication, social_account)

    response = http_client.get(
      "/#{API_VERSION}/#{CGI.escape(publication.external_post_id)}/comments",
      { fields: 'id,message,from,created_time,parent{id}', access_token: social_account.access_token }
    )
    return [] unless response.success?

    Array(parse_json(response.body)['data']).filter_map { |row| build_interaction(row, publication.external_post_id, since) }.select(&:valid?)
  rescue Faraday::Error, Timeout::Error => e
    Rails.logger.warn("[GlintReach] facebook_fetch_interactions_error pub=#{publication.id} error=#{e.class}")
    []
  end

  def parse_webhook(payload:)
    changes = Array(payload['entry']).flat_map { |entry| Array(entry['changes']) }
    changes.filter_map { |change| build_webhook_interaction(change) }.select(&:valid?)
  end

  def send_reply(social_account:, external_post_id:, body:, parent_external_id: nil)
    target = parent_external_id.presence || external_post_id
    return nil unless replyable?(target, social_account, body)

    response = http_client.post("/#{API_VERSION}/#{CGI.escape(target)}/comments") do |req|
      req.headers['Content-Type'] = 'application/json'
      req.body = JSON.generate(message: body.to_s, access_token: social_account.access_token)
    end
    response.success? ? parse_json(response.body)['id'].presence : nil
  rescue Faraday::Error, Timeout::Error => e
    Rails.logger.warn("[GlintReach] facebook_send_reply_error target=#{target} error=#{e.class}")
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

    occurred_at = parse_time(row['created_time'])
    return nil if stale_interaction?(occurred_at, since)

    GlintReach::Ingestion::Interaction.new(
      provider: 'facebook', external_id: row['id'], external_post_id: external_post_id,
      parent_external_id: row.dig('parent', 'id'), author_external_id: row.dig('from', 'id'),
      author_name: row.dig('from', 'name') || 'Facebook user', body: row['message'],
      occurred_at: occurred_at || Time.current, kind: :comment
    )
  end

  def build_webhook_interaction(change)
    val = change.is_a?(Hash) ? change['value'] : nil
    return nil unless val.is_a?(Hash) && val['item'] == 'comment' && val['comment_id'].present?

    GlintReach::Ingestion::Interaction.new(
      provider: 'facebook', external_id: val['comment_id'], external_post_id: val['post_id'],
      parent_external_id: val['parent_id'], author_external_id: val.dig('from', 'id'),
      author_name: val.dig('from', 'name') || 'Facebook user', body: val['message'],
      occurred_at: val['created_time'] ? Time.zone.at(val['created_time'].to_i) : Time.current, kind: :comment
    )
  end
end
