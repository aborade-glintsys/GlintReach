# Instagram Business OAuth 2.0 adapter via Meta Graph API.
class GlintReach::Social::Providers::Instagram < GlintReach::Social::Providers::MetaBase
  REQUIRED_SCOPES = %w[instagram_basic instagram_content_publish pages_show_list].freeze
  OPTIONAL_SCOPES = %w[instagram_manage_comments].freeze

  BUSINESS_CAPABILITIES = GlintReach::Social::Capabilities.new(
    post_types: %w[image],
    max_text_length: 2_200,
    max_images: 1,
    image_mime_types: %w[image/jpeg image/png],
    supports_video: false,
    supports_scheduling_natively: false,
    supports_refresh: false,
    token_lifetime_days: 60
  ).freeze

  def key = 'instagram'
  def display_name = 'Instagram'
  def required_scopes = REQUIRED_SCOPES
  def optional_scopes = OPTIONAL_SCOPES

  def approval_notes
    'Requires a Meta App with an Instagram Business or Creator account linked to a Facebook Page ' \
      'and permissions: instagram_basic, instagram_content_publish, pages_show_list ' \
      '(plus instagram_manage_comments for comment sync).'
  end

  def capabilities(account_type: 'business')
    _ = account_type
    BUSINESS_CAPABILITIES
  end

  def fetch_identity(access_token:)
    pages = fetch_pages(access_token, fields: 'id,name,instagram_business_account{id,username,name,profile_picture_url}')
    ig = pages.filter_map { |p| p['instagram_business_account'] }.first
    raise GlintReach::Social::Error::TokenExchangeFailed, 'No linked Instagram Business account found' if ig.blank?

    username = ig['username'].to_s.presence
    GlintReach::Social::Identity.new(
      provider_account_id: ig['id'].to_s,
      provider_account_type: 'business',
      display_name: (ig['name'].presence || username || ig['id']).to_s.truncate(255),
      profile_url: username ? "https://www.instagram.com/#{username}" : nil,
      avatar_url: ig['profile_picture_url'].presence
    )
  end
end
