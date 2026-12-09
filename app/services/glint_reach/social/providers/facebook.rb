# Facebook Pages OAuth 2.0 adapter via Meta Graph API.
class GlintReach::Social::Providers::Facebook < GlintReach::Social::Providers::MetaBase
  REQUIRED_SCOPES = %w[pages_show_list pages_read_engagement pages_manage_posts].freeze
  OPTIONAL_SCOPES = %w[pages_manage_engagement].freeze

  PAGE_CAPABILITIES = GlintReach::Social::Capabilities.new(
    post_types: %w[text image],
    max_text_length: 63_206,
    max_images: 1,
    image_mime_types: %w[image/jpeg image/png image/gif image/webp],
    supports_video: false,
    supports_scheduling_natively: false,
    supports_refresh: false,
    token_lifetime_days: 60
  ).freeze

  def key = 'facebook'
  def display_name = 'Facebook'
  def required_scopes = REQUIRED_SCOPES
  def optional_scopes = OPTIONAL_SCOPES

  def approval_notes
    'Requires a Meta App with Facebook Login for Business and permissions: pages_show_list, ' \
      'pages_read_engagement, pages_manage_posts (plus pages_manage_engagement for comment sync).'
  end

  def capabilities(account_type: 'page')
    _ = account_type
    PAGE_CAPABILITIES
  end

  def fetch_identity(access_token:)
    page = fetch_pages(access_token, fields: 'id,name,link,picture{url}').first
    raise GlintReach::Social::Error::TokenExchangeFailed, 'No managed Facebook Page found' if page.blank?

    GlintReach::Social::Identity.new(
      provider_account_id: page['id'].to_s,
      provider_account_type: 'page',
      display_name: page['name'].to_s.presence&.truncate(255) || page['id'].to_s,
      profile_url: page['link'].presence,
      avatar_url: page.dig('picture', 'data', 'url').presence
    )
  end
end
