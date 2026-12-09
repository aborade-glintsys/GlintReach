# Shared Meta (Facebook Graph API) OAuth 2.0 base for Facebook Pages and Instagram Business.
# Credentials come from InstallationConfig: GLINT_REACH_META_APP_ID & GLINT_REACH_META_APP_SECRET.
class GlintReach::Social::Providers::MetaBase < GlintReach::Social::Providers::Base
  OAUTH_HOST = 'www.facebook.com'.freeze
  GRAPH_HOST = 'graph.facebook.com'.freeze
  API_VERSION = ENV.fetch('GLINT_REACH_META_API_VERSION', 'v21.0')

  def configured?
    app_id.present? && app_secret.present?
  end

  def authorize_url(state:, code_challenge:, redirect_uri:)
    _ = code_challenge
    ensure_configured!
    query = URI.encode_www_form(
      client_id: app_id, redirect_uri: redirect_uri, state: state,
      response_type: 'code', scope: requested_scopes.join(',')
    )
    "https://#{OAUTH_HOST}/#{API_VERSION}/dialog/oauth?#{query}"
  end

  def exchange_code(code:, code_verifier:, redirect_uri:)
    _ = code_verifier
    ensure_configured!
    response = http_connection(GRAPH_HOST).get("/#{API_VERSION}/oauth/access_token", {
                                                 client_id: app_id, client_secret: app_secret, redirect_uri: redirect_uri, code: code
                                               })
    data = handle_graph_response(response)
    build_token_set(data)
  rescue Faraday::Error => e
    raise GlintReach::Social::Error::ProviderUnavailable, e.message
  end

  def revoke(access_token)
    return if access_token.blank? || !configured?

    http_connection(GRAPH_HOST).delete("/#{API_VERSION}/me/permissions", { access_token: access_token })
  rescue Faraday::Error => e
    Rails.logger.warn("[GlintReach] Meta token revoke failed: #{e.class}")
  end

  private

  def app_id
    InstallationConfig.find_by(name: 'GLINT_REACH_META_APP_ID')&.value.presence
  end

  def app_secret
    InstallationConfig.find_by(name: 'GLINT_REACH_META_APP_SECRET')&.value.presence
  end

  def ensure_configured!
    raise GlintReach::Social::Error::NotConfigured, I18n.t('errors.glint_reach.social.not_configured') unless configured?
  end

  def handle_graph_response(response)
    return parse_json(response.body) if response.status.between?(200, 299)
    raise GlintReach::Social::Error::ProviderUnavailable, "HTTP #{response.status}" if response.status >= 500

    raise GlintReach::Social::Error::TokenExchangeFailed, "HTTP #{response.status}"
  end

  def build_token_set(data)
    token = data['access_token'].to_s
    raise GlintReach::Social::Error::TokenExchangeFailed, 'Missing access_token' if token.blank?

    expires_at = data['expires_in'].to_i.positive? ? Time.current + data['expires_in'].to_i.seconds : nil
    GlintReach::Social::TokenSet.new(
      access_token: token, refresh_token: nil, expires_at: expires_at,
      refresh_expires_at: nil, scopes: requested_scopes, id_token: nil
    )
  end

  def fetch_pages(access_token, fields:)
    response = http_connection(GRAPH_HOST).get("/#{API_VERSION}/me/accounts", {
                                                 fields: fields, access_token: access_token
                                               })
    handle_graph_response(response)['data'] || []
  rescue Faraday::Error => e
    raise GlintReach::Social::Error::ProviderUnavailable, e.message
  end
end
