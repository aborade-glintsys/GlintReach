# Publishes approved text posts to X via the official X API v2 (/2/tweets).
class GlintReach::Publishers::X < GlintReach::Publishers::Base
  include GlintReach::Publishers::HttpHelpers

  API_ORIGIN = 'https://api.x.com'.freeze

  def key = 'x'

  def validate(variant:, social_account:)
    verify_connection!(social_account, required_scope: 'tweet.write')
    verify_text_and_assets!(variant, social_account.capabilities)
  end

  def publish(variant:, social_account:, publication:)
    _ = publication
    validate(variant: variant, social_account: social_account)
    response = safe_post(API_ORIGIN, '/2/tweets') do |req|
      req.headers['Authorization'] = "Bearer #{social_account.access_token}"
      req.headers['Content-Type'] = 'application/json'
      req.body = JSON.generate(text: compose_text(variant))
    end
    classify_http_error!(response) unless response.status.between?(200, 299)

    tweet_id = parse_json_body(response.body).dig('data', 'id').to_s
    raise GlintReach::Publishers::Error::AmbiguousOutcome, 'Missing tweet ID from X.' if tweet_id.blank?

    GlintReach::Publishers::Result.new(
      external_post_id: tweet_id,
      external_post_url: "https://x.com/i/web/status/#{tweet_id}",
      metadata: { 'http_status' => response.status }
    )
  end

  def fetch_status(external_post_id:, social_account:)
    verify_connection!(social_account, required_scope: 'tweet.read')
    response = http_connection(API_ORIGIN).get("/2/tweets/#{CGI.escape(external_post_id.to_s)}") do |req|
      req.headers['Authorization'] = "Bearer #{social_account.access_token}"
    end
    classify_http_error!(response) unless response.status.between?(200, 299)
    { http_status: response.status, found: true }
  rescue Faraday::Error => e
    raise GlintReach::Publishers::Error::TransientError, e.message
  end
end
