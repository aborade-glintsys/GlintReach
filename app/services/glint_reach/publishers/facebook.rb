# Publishes approved text or single-image posts to a Facebook Page via Meta Graph API.
class GlintReach::Publishers::Facebook < GlintReach::Publishers::Base
  include GlintReach::Publishers::HttpHelpers

  API_ORIGIN = 'https://graph.facebook.com'.freeze
  API_VERSION = ENV.fetch('GLINT_REACH_META_API_VERSION', 'v21.0')

  def key = 'facebook'

  def validate(variant:, social_account:)
    verify_connection!(social_account, required_scope: 'pages_manage_posts')
    verify_text_and_assets!(variant, social_account.capabilities)
  end

  def publish(variant:, social_account:, publication:)
    _ = publication
    validate(variant: variant, social_account: social_account)
    asset = variant.assets.first
    response = asset ? post_photo(variant, social_account, asset) : post_feed(variant, social_account)
    classify_http_error!(response) unless response.status.between?(200, 299)

    data = parse_json_body(response.body)
    post_id = (data['post_id'].presence || data['id'].presence).to_s
    raise GlintReach::Publishers::Error::AmbiguousOutcome, 'Missing post ID from Facebook.' if post_id.blank?

    GlintReach::Publishers::Result.new(
      external_post_id: post_id,
      external_post_url: "https://www.facebook.com/#{post_id}",
      metadata: { 'http_status' => response.status }
    )
  end

  def fetch_status(external_post_id:, social_account:)
    verify_connection!(social_account, required_scope: 'pages_read_engagement')
    response = http_connection(API_ORIGIN).get("/#{API_VERSION}/#{CGI.escape(external_post_id.to_s)}",
                                               { access_token: social_account.access_token })
    classify_http_error!(response) unless response.status.between?(200, 299)
    { http_status: response.status, found: true }
  rescue Faraday::Error => e
    raise GlintReach::Publishers::Error::TransientError, e.message
  end

  private

  def post_feed(variant, social_account)
    safe_post(API_ORIGIN, "/#{API_VERSION}/#{social_account.provider_account_id}/feed") do |req|
      req.headers['Content-Type'] = 'application/json'
      req.body = JSON.generate(message: compose_text(variant), access_token: social_account.access_token)
    end
  end

  def post_photo(variant, social_account, asset)
    safe_post(API_ORIGIN, "/#{API_VERSION}/#{social_account.provider_account_id}/photos") do |req|
      req.headers['Content-Type'] = 'application/json'
      req.body = JSON.generate(
        caption: compose_text(variant), url: public_asset_url(asset), access_token: social_account.access_token
      )
    end
  end
end
