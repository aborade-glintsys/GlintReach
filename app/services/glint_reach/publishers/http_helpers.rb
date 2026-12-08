# Shared validation, error classification, and safe HTTP helpers for GlintReach publishers.
module GlintReach::Publishers::HttpHelpers
  private

  def verify_connection!(social_account, required_scope:)
    raise GlintReach::Publishers::Error::AuthExpired, 'Social account is not connected.' unless social_account&.connected?

    if social_account.access_token.blank? || social_account.token_expired?
      raise GlintReach::Publishers::Error::AuthExpired, 'Access token is missing or expired.'
    end
    return if required_scope.blank? || Array(social_account.granted_scopes).include?(required_scope)

    raise GlintReach::Publishers::Error::PermissionDenied, "Missing #{required_scope} scope."
  end

  def verify_text_and_assets!(variant, caps, require_image: false)
    text = compose_text(variant)
    raise GlintReach::Publishers::Error::ValidationError, 'Post text cannot be blank.' if text.blank?
    if text.length > caps.max_text_length
      raise GlintReach::Publishers::Error::ValidationError, "Post text exceeds #{caps.max_text_length} characters."
    end

    assets = variant.assets.to_a
    raise GlintReach::Publishers::Error::ValidationError, 'An image asset is required for this channel.' if require_image && assets.empty?
    return if assets.size <= caps.max_images

    raise GlintReach::Publishers::Error::ValidationError, "Channel allows at most #{caps.max_images} image(s)."
  end

  def safe_post(origin, path, &)
    http_connection(origin).post(path, &)
  rescue Faraday::ConnectionFailed => e
    if e.wrapped_exception.is_a?(Errno::ECONNREFUSED) || e.wrapped_exception.is_a?(SocketError)
      raise GlintReach::Publishers::Error::TransientError, e.message
    end

    raise GlintReach::Publishers::Error::AmbiguousOutcome, e.message
  rescue Faraday::Error, Timeout::Error => e
    raise GlintReach::Publishers::Error::AmbiguousOutcome, e.message
  end

  def classify_http_error!(response)
    status = response.status
    raise GlintReach::Publishers::Error::AuthExpired.new('Authentication expired.', http_status: status) if status == 401
    raise GlintReach::Publishers::Error::PermissionDenied.new('Permission denied.', http_status: status) if status == 403

    if status == 429
      raise GlintReach::Publishers::Error::RateLimited.new(
        'Rate limited.', http_status: status, retry_after: parse_retry_after(response.headers['retry-after'])
      )
    end
    raise GlintReach::Publishers::Error::TransientError.new("Provider HTTP #{status}", http_status: status) if status >= 500

    raise GlintReach::Publishers::Error::ValidationError.new("Provider rejected request (HTTP #{status}).", http_status: status)
  end

  def parse_json_body(body)
    JSON.parse(body.to_s)
  rescue JSON::ParserError
    {}
  end

  def public_asset_url(asset)
    return nil unless asset&.file&.attached?

    Rails.application.routes.url_helpers.rails_blob_url(
      asset.file, host: ENV.fetch('FRONTEND_URL', 'http://localhost:3000')
    )
  end
end
