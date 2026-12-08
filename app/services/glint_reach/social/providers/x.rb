# X (Twitter) OAuth 2.0 with PKCE adapter.
# Credentials come from InstallationConfig: GLINT_REACH_X_CLIENT_ID & GLINT_REACH_X_CLIENT_SECRET.
class GlintReach::Social::Providers::X < GlintReach::Social::Providers::Base
  OAUTH_HOST = 'twitter.com'.freeze
  API_HOST = 'api.x.com'.freeze
  REQUIRED_SCOPES = %w[tweet.read tweet.write users.read offline.access].freeze

  USER_CAPABILITIES = GlintReach::Social::Capabilities.new(
    post_types: %w[text],
    max_text_length: 280,
    max_images: 0,
    image_mime_types: [],
    supports_video: false,
    supports_scheduling_natively: false,
    supports_refresh: true,
    token_lifetime_days: 1
  ).freeze

  def key = 'x'
  def display_name = 'X'
  def required_scopes = REQUIRED_SCOPES

  def approval_notes
    'Requires an X Developer App with OAuth 2.0 User Context enabled and scopes: ' \
      'tweet.read, tweet.write, users.read, offline.access.'
  end

  def configured?
    client_id.present? && client_secret.present?
  end

  def capabilities(account_type: 'member')
    _ = account_type
    USER_CAPABILITIES
  end

  def authorize_url(state:, code_challenge:, redirect_uri:)
    ensure_configured!
    query = URI.encode_www_form(
      response_type: 'code', client_id: client_id, redirect_uri: redirect_uri,
      state: state, scope: requested_scopes.join(' '),
      code_challenge: code_challenge, code_challenge_method: 'S256'
    )
    "https://#{OAUTH_HOST}/i/oauth2/authorize?#{query}"
  end

  def exchange_code(code:, code_verifier:, redirect_uri:)
    ensure_configured!
    data = post_token(grant_type: 'authorization_code', code: code, redirect_uri: redirect_uri, code_verifier: code_verifier)
    build_token_set(data)
  end

  def refresh(refresh_token)
    ensure_configured!
    data = post_token(grant_type: 'refresh_token', refresh_token: refresh_token)
    build_token_set(data)
  end

  def fetch_identity(access_token:)
    response = http_connection(API_HOST).get('/2/users/me', { 'user.fields' => 'profile_image_url' }) do |req|
      req.headers['Authorization'] = "Bearer #{access_token}"
    end
    data = handle_response(response)['data'] || {}
    raise GlintReach::Social::Error::TokenExchangeFailed, 'Missing X user id' if data['id'].blank?

    username = data['username'].to_s.presence
    GlintReach::Social::Identity.new(
      provider_account_id: data['id'].to_s, provider_account_type: 'member',
      display_name: (data['name'].presence || username || data['id']).to_s.truncate(255),
      profile_url: username ? "https://x.com/#{username}" : nil,
      avatar_url: data['profile_image_url'].presence
    )
  rescue Faraday::Error => e
    raise GlintReach::Social::Error::ProviderUnavailable, e.message
  end

  def revoke(access_token)
    return if access_token.blank? || !configured?

    post_basic('/2/oauth2/revoke', token: access_token, token_type_hint: 'access_token')
  rescue Faraday::Error => e
    Rails.logger.warn("[GlintReach] X token revoke failed: #{e.class}")
  end

  private

  def client_id
    InstallationConfig.find_by(name: 'GLINT_REACH_X_CLIENT_ID')&.value.presence
  end

  def client_secret
    InstallationConfig.find_by(name: 'GLINT_REACH_X_CLIENT_SECRET')&.value.presence
  end

  def ensure_configured!
    raise GlintReach::Social::Error::NotConfigured, I18n.t('errors.glint_reach.social.not_configured') unless configured?
  end

  def post_token(params)
    response = post_basic('/2/oauth2/token', params)
    handle_response(response)
  rescue Faraday::Error => e
    raise GlintReach::Social::Error::ProviderUnavailable, e.message
  end

  def post_basic(path, params)
    basic = Base64.strict_encode64("#{client_id}:#{client_secret}")
    http_connection(API_HOST).post(path) do |req|
      req.headers['Authorization'] = "Basic #{basic}"
      req.headers['Content-Type'] = 'application/x-www-form-urlencoded'
      req.body = URI.encode_www_form(params)
    end
  end

  def handle_response(response)
    return parse_json(response.body) if response.status.between?(200, 299)
    raise GlintReach::Social::Error::ProviderUnavailable, "HTTP #{response.status}" if response.status >= 500

    raise GlintReach::Social::Error::TokenExchangeFailed, "HTTP #{response.status}"
  end

  def build_token_set(data)
    token = data['access_token'].to_s
    raise GlintReach::Social::Error::TokenExchangeFailed, 'Missing access_token' if token.blank?

    expires_at = data['expires_in'].to_i.positive? ? Time.current + data['expires_in'].to_i.seconds : nil
    GlintReach::Social::TokenSet.new(
      access_token: token, refresh_token: data['refresh_token'].presence,
      expires_at: expires_at, refresh_expires_at: nil,
      scopes: data['scope'].to_s.split(/[\s,]+/).compact_blank.uniq, id_token: nil
    )
  end
end
