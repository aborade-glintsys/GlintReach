# Publishes approved single-image posts to an Instagram Business account via Meta Content Publishing API.
class GlintReach::Publishers::Instagram < GlintReach::Publishers::Base
  include GlintReach::Publishers::HttpHelpers

  API_ORIGIN = 'https://graph.facebook.com'.freeze
  API_VERSION = ENV.fetch('GLINT_REACH_META_API_VERSION', 'v21.0')

  def key = 'instagram'

  def validate(variant:, social_account:)
    verify_connection!(social_account, required_scope: 'instagram_content_publish')
    verify_text_and_assets!(variant, social_account.capabilities, require_image: true)
  end

  def publish(variant:, social_account:, publication:)
    _ = publication
    validate(variant: variant, social_account: social_account)
    creation_id = create_media_container(variant, social_account)
    media_id = publish_media_container(creation_id, social_account)

    GlintReach::Publishers::Result.new(
      external_post_id: media_id,
      external_post_url: nil,
      metadata: { 'creation_id' => creation_id }
    )
  end

  def fetch_status(external_post_id:, social_account:)
    verify_connection!(social_account, required_scope: 'instagram_basic')
    response = http_connection(API_ORIGIN).get("/#{API_VERSION}/#{CGI.escape(external_post_id.to_s)}",
                                               { fields: 'id,permalink', access_token: social_account.access_token })
    classify_http_error!(response) unless response.status.between?(200, 299)
    { http_status: response.status, found: true }
  rescue Faraday::Error => e
    raise GlintReach::Publishers::Error::TransientError, e.message
  end

  private

  def create_media_container(variant, social_account)
    response = safe_post(API_ORIGIN, "/#{API_VERSION}/#{social_account.provider_account_id}/media") do |req|
      req.headers['Content-Type'] = 'application/json'
      req.body = JSON.generate(
        image_url: public_asset_url(variant.assets.first),
        caption: compose_text(variant),
        access_token: social_account.access_token
      )
    end
    classify_http_error!(response) unless response.status.between?(200, 299)
    creation_id = parse_json_body(response.body)['id'].to_s
    raise GlintReach::Publishers::Error::TransientError, 'Missing Instagram creation_id.' if creation_id.blank?

    creation_id
  end

  def publish_media_container(creation_id, social_account)
    response = safe_post(API_ORIGIN, "/#{API_VERSION}/#{social_account.provider_account_id}/media_publish") do |req|
      req.headers['Content-Type'] = 'application/json'
      req.body = JSON.generate(creation_id: creation_id, access_token: social_account.access_token)
    end
    classify_http_error!(response) unless response.status.between?(200, 299)
    media_id = parse_json_body(response.body)['id'].to_s
    raise GlintReach::Publishers::Error::AmbiguousOutcome, 'Missing published media ID from Instagram.' if media_id.blank?

    media_id
  end
end
