# X (Twitter) reply ingestion and two-way reply adapter via X API v2.
class GlintReach::Ingestion::Providers::X < GlintReach::Ingestion::Providers::Base
  API_BASE = 'https://api.x.com'.freeze
  OPEN_TIMEOUT = 5
  READ_TIMEOUT = 15

  def supported? = true
  def reply_supported? = true
  def required_read_scopes = %w[tweet.read].freeze
  def required_reply_scopes = %w[tweet.write].freeze

  def fetch_interactions(publication:, social_account:, since: nil)
    return [] unless fetchable?(publication, social_account)

    response = http_client(social_account.access_token).get('/2/tweets/search/recent', search_params(publication, since))
    return [] unless response.success?

    Array(parse_json(response.body)['data']).filter_map { |tweet| build_interaction(tweet, publication.external_post_id) }.select(&:valid?)
  rescue Faraday::Error, Timeout::Error => e
    Rails.logger.warn("[GlintReach] x_fetch_interactions_error pub=#{publication.id} error=#{e.class}")
    []
  end

  def send_reply(social_account:, external_post_id:, body:, parent_external_id: nil)
    target = parent_external_id.presence || external_post_id
    return nil unless replyable?(target, social_account, body)

    response = http_client(social_account.access_token).post('/2/tweets') do |req|
      req.headers['Content-Type'] = 'application/json'
      req.body = JSON.generate(text: body.to_s, reply: { in_reply_to_tweet_id: target.to_s })
    end
    response.success? ? parse_json(response.body).dig('data', 'id').presence : nil
  rescue Faraday::Error, Timeout::Error => e
    Rails.logger.warn("[GlintReach] x_send_reply_error target=#{target} error=#{e.class}")
    nil
  end

  private

  def fetchable?(publication, social_account)
    publication.external_post_id.present? && social_account&.access_token.present?
  end

  def replyable?(target, social_account, body)
    target.present? && social_account&.access_token.present? && body.present?
  end

  def search_params(publication, since)
    params = { 'query' => "conversation_id:#{publication.external_post_id}", 'tweet.fields' => 'author_id,created_at' }
    params['start_time'] = since.utc.iso8601 if since.present?
    params
  end

  def http_client(token)
    Faraday.new(url: API_BASE) do |f|
      f.options.open_timeout = OPEN_TIMEOUT
      f.options.timeout = READ_TIMEOUT
      f.headers['Authorization'] = "Bearer #{token}"
    end
  end

  def build_interaction(tweet, external_post_id)
    return nil unless tweet.is_a?(Hash) && tweet['id'].to_s != external_post_id.to_s

    GlintReach::Ingestion::Interaction.new(
      provider: 'x', external_id: tweet['id'], external_post_id: external_post_id,
      author_external_id: tweet['author_id'], author_name: "X user #{tweet['author_id']}",
      body: tweet['text'], occurred_at: parse_time(tweet['created_at']) || Time.current, kind: :comment
    )
  end

  def parse_time(raw)
    raw.present? ? Time.zone.parse(raw.to_s) : nil
  rescue ArgumentError
    nil
  end

  def parse_json(raw)
    JSON.parse(raw.to_s)
  rescue JSON::ParserError
    {}
  end
end
