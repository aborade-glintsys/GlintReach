# Publishes approved photo posts to TikTok via the TikTok Content Posting API v2.
class GlintReach::Publishers::Tiktok < GlintReach::Publishers::Base
  include GlintReach::Publishers::HttpHelpers

  API_ORIGIN = 'https://open.tiktokapis.com'.freeze

  def key = 'tiktok'

  def validate(variant:, social_account:)
    verify_connection!(social_account, required_scope: 'video.publish')
    verify_text_and_assets!(variant, social_account.capabilities, require_image: true)
  end

  def publish(variant:, social_account:, publication:)
    _ = publication
    validate(variant: variant, social_account: social_account)
    response = safe_post(API_ORIGIN, '/v2/post/publish/content/init/') do |req|
      req.headers['Authorization'] = "Bearer #{social_account.access_token}"
      req.headers['Content-Type'] = 'application/json; charset=UTF-8'
      req.body = JSON.generate(build_payload(variant))
    end
    classify_http_error!(response) unless response.status.between?(200, 299)

    publish_id = parse_json_body(response.body).dig('data', 'publish_id').to_s
    raise GlintReach::Publishers::Error::AmbiguousOutcome, 'Missing publish_id from TikTok.' if publish_id.blank?

    GlintReach::Publishers::Result.new(
      external_post_id: publish_id,
      external_post_url: nil,
      metadata: { 'http_status' => response.status }
    )
  end

  def fetch_status(external_post_id:, social_account:)
    verify_connection!(social_account, required_scope: 'video.publish')
    response = safe_post(API_ORIGIN, '/v2/post/publish/status/fetch/') do |req|
      req.headers['Authorization'] = "Bearer #{social_account.access_token}"
      req.headers['Content-Type'] = 'application/json; charset=UTF-8'
      req.body = JSON.generate(publish_id: external_post_id.to_s)
    end
    classify_http_error!(response) unless response.status.between?(200, 299)
    { http_status: response.status, found: true }
  end

  private

  def build_payload(variant)
    {
      post_info: { title: compose_text(variant).truncate(90), description: compose_text(variant) },
      source_info: { source: 'PULL_FROM_URL', photo_cover_index: 0, photo_images: [public_asset_url(variant.assets.first)] },
      post_mode: 'DIRECT_POST',
      media_type: 'PHOTO'
    }
  end
end
