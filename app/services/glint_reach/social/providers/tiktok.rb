# TikTok Login Kit v2 OAuth with PKCE adapter.
# Credentials come from InstallationConfig: GLINT_REACH_TIKTOK_CLIENT_KEY & GLINT_REACH_TIKTOK_CLIENT_SECRET.
class GlintReach::Social::Providers::Tiktok < GlintReach::Social::Providers::Base
  OAUTH_HOST = 'www.tiktok.com'.freeze
  API_HOST = 'open.tiktokapis.com'.freeze
  REQUIRED_SCOPES = %w[user.info.basic video.publish].freeze

  CREATOR_CAPABILITIES = GlintReach::Social::Capabilities.new(
    post_types: %w[image],
    max_text_length: 2_200,
    max_images: 1,
    image_mime_types: %w[image/jpeg image/png image/webp],
    supports_video: false,
    supports_scheduling_natively: false,
    supports_refresh: true,
    token_lifetime_days: 1
  ).freeze

  def key = 'tiktok'
  def display_name = 'TikTok'
  def required_scopes = REQUIRED_SCOPES

  def approval_notes
    'Requires a TikTok for Developers App with Login Kit and Content Posting API approved ' \
      '(scopes: user.info.basic, video.publish).'
  end

  def configured?
    client_key.present? && client_secret.present?
  end

  def capabilities(account_type: 'creator')
    _ = account_type
    CREATOR_CAPABILITIES
  end

  def authorize_url(state:, code_challenge:, redirect_uri:)
    ensure_configured!
    query = URI.encode_www_form(
      client_key: client_key, redirect_uri: redirect_uri, state: state,
      response_type: 'code', scope: requested_scopes.join(','),
      code_challenge: code_challenge, code_challenge_method: 'S256'
    )
    "https://#{OAUTH_HOST}/v2/auth/authorize/?#{query}"
  end

  def exchange_code(code:, code_verifier:, redirect_uri:)
    ensure_configured!
    data = post_form('/v2/oauth/token/', client_key: client_key, client_secret: client_secret,
                                         grant_type: 'authorization_code', code: code,
                                         redirect_uri: redirect_uri, code_verifier: code_verifier)
    build_token_set(data)
  end

  def refresh(refresh_token)
    ensure_configured!
    data = post_form('/v2/oauth/token/', client_key: client_key, client_secret: client_secret,
                                         grant_type: 'refresh_token', refresh_token: refresh_token)
    build_token_set(data)
  end

  def fetch_identity(access_token:)
    response = http_connection(API_HOST).get('/v2/user/info/', { fields: 'open_id,display_name,avatar_url' }) do |req|
      req.headers['Authorization'] = "Bearer #{access_token}"
    end
    user = handle_response(response).dig('data', 'user') || {}
    raise GlintReach::Social::Error::TokenExchangeFailed, 'Missing TikTok open_id' if user['open_id'].blank?

    GlintReach::Social::Identity.new(
      provider_account_id: user['open_id'].to_s, provider_account_type: 'creator',
      display_name: (user['display_name'].presence || user['open_id']).to_s.truncate(255),
      profile_url: nil, avatar_url: user['avatar_url'].presence
    )
  rescue Faraday::Error => e
    raise GlintReach::Social::Error::ProviderUnavailable, e.message
  end

  def revoke(access_token)
    return if access_token.blank? || !configured?

    post_form('/v2/oauth/revoke/', client_key: client_key, client_secret: client_secret, token: access_token)
  rescue Faraday::Error, GlintReach::Social::Error => e
    Rails.logger.warn("[GlintReach] TikTok token revoke failed: #{e.class}")
  end

  private

  def client_key
    InstallationConfig.find_by(name: 'GLINT_REACH_TIKTOK_CLIENT_KEY')&.value.presence
  end

  def client_secret
    InstallationConfig.find_by(name: 'GLINT_REACH_TIKTOK_CLIENT_SECRET')&.value.presence
  end

  def ensure_configured!
    raise GlintReach::Social::Error::NotConfigured, I18n.t('errors.glint_reach.social.not_configured') unless configured?
  end

  def post_form(path, params)
    response = http_connection(API_HOST).post(path) do |req|
      req.headers['Content-Type'] = 'application/x-www-form-urlencoded'
      req.body = URI.encode_www_form(params)
    end
    handle_response(response)
  rescue Faraday::Error => e
    raise GlintReach::Social::Error::ProviderUnavailable, e.message
  end

  def handle_response(response)
    return parse_json(response.body) if response.status.between?(200, 299)
    raise GlintReach::Social::Error::ProviderUnavailable, "HTTP #{response.status}" if response.status >= 500

    raise GlintReach::Social::Error::TokenExchangeFailed, "HTTP #{response.status}"
  end

  def build_token_set(data)
    token = data['access_token'].to_s
    raise GlintReach::Social::Error::TokenExchangeFailed, 'Missing access_token' if token.blank?

    GlintReach::Social::TokenSet.new(
      access_token: token, refresh_token: data['refresh_token'].presence,
      expires_at: expiry_from(data['expires_in']), refresh_expires_at: expiry_from(data['refresh_expires_in']),
      scopes: data['scope'].to_s.split(/[\s,]+/).compact_blank.uniq, id_token: nil
    )
  end

  def expiry_from(seconds)
    seconds.to_i.positive? ? Time.current + seconds.to_i.seconds : nil
  end
end
