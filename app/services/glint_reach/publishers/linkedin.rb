# Publishes approved text or single-image posts to a LinkedIn personal member profile via the
# official LinkedIn REST Posts API (/rest/posts) and Images API (/rest/images?action=initializeUpload).
# LinkedIn does not support an idempotency key on /rest/posts, so read timeouts after sending the
# post raise AmbiguousOutcome and are never auto-retried.
class GlintReach::Publishers::Linkedin < GlintReach::Publishers::Base
  API_ORIGIN = 'https://api.linkedin.com'.freeze
  DEFAULT_API_VERSION = '202609'.freeze
  ALLOWED_VISIBILITIES = %w[PUBLIC CONNECTIONS].freeze
  ALLOWED_UPLOAD_HOSTS = /\A(?:[a-z0-9-]+\.)*(?:linkedin\.com|licdn\.com)\z/i

  def key = 'linkedin'

  def validate(variant:, social_account:)
    check_account!(social_account)
    caps = social_account.capabilities
    text = compose_text(variant)
    raise GlintReach::Publishers::Error::ValidationError, 'Post text cannot be blank.' if text.blank?
    if text.length > caps.max_text_length
      raise GlintReach::Publishers::Error::ValidationError, "Post text exceeds #{caps.max_text_length} characters."
    end

    check_assets!(variant.assets.to_a, caps)
  end

  def publish(variant:, social_account:, publication:)
    validate(variant: variant, social_account: social_account)
    image_urn = upload_first_image(variant.assets.first, social_account) if variant.assets.any?
    create_post(variant: variant, social_account: social_account, image_urn: image_urn, publication: publication)
  end

  def fetch_status(external_post_id:, social_account:)
    check_account!(social_account)
    encoded = CGI.escape(external_post_id.to_s)
    response = http_connection(API_ORIGIN).get("/rest/posts/#{encoded}") { |req| apply_headers(req, social_account.access_token) }
    classify_error!(response, stage: :status) unless response.status.between?(200, 299)
    { http_status: response.status, found: true }
  rescue Faraday::Error => e
    raise GlintReach::Publishers::Error::TransientError, e.message
  end

  private

  def api_version
    ENV.fetch('GLINT_REACH_LINKEDIN_API_VERSION', DEFAULT_API_VERSION).presence || DEFAULT_API_VERSION
  end

  def visibility
    configured = ENV.fetch('GLINT_REACH_LINKEDIN_VISIBILITY', 'PUBLIC').to_s.upcase
    ALLOWED_VISIBILITIES.include?(configured) ? configured : 'PUBLIC'
  end

  def author_urn(social_account)
    "urn:li:person:#{social_account.provider_account_id}"
  end

  def check_account!(social_account)
    raise GlintReach::Publishers::Error::AuthExpired, 'Social account is not connected.' unless social_account&.connected?

    if social_account.access_token.blank? || social_account.token_expired?
      raise GlintReach::Publishers::Error::AuthExpired,
            'Access token is missing or expired.'
    end
    return if social_account.granted_scopes.include?('w_member_social')

    raise GlintReach::Publishers::Error::PermissionDenied, 'Missing w_member_social scope.'
  end

  def check_assets!(assets, caps)
    if assets.size > caps.max_images
      raise GlintReach::Publishers::Error::ValidationError, "LinkedIn allows at most #{caps.max_images} image per post."
    end

    assets.each do |asset|
      next if caps.image_mime_types.include?(asset.content_type)

      raise GlintReach::Publishers::Error::ValidationError, "Unsupported image format for LinkedIn (#{asset.content_type})."
    end
  end

  def apply_headers(req, token, json: false)
    req.headers['Authorization'] = "Bearer #{token}"
    req.headers['Linkedin-Version'] = api_version
    req.headers['X-Restli-Protocol-Version'] = '2.0.0'
    req.headers['Content-Type'] = 'application/json' if json
  end

  def upload_first_image(asset, social_account)
    image_urn, upload_url = initialize_image_upload(social_account)
    put_image_bytes(asset, upload_url, social_account.access_token)
    image_urn
  end

  def initialize_image_upload(social_account)
    response = http_connection(API_ORIGIN).post('/rest/images?action=initializeUpload') do |req|
      apply_headers(req, social_account.access_token, json: true)
      req.body = JSON.generate({ initializeUploadRequest: { owner: author_urn(social_account) } })
    end
    classify_error!(response, stage: :upload) unless response.status.between?(200, 299)
    value = JSON.parse(response.body).fetch('value', {})
    image_urn = value['image'].to_s
    upload_url = validated_upload_url!(value['uploadUrl'])
    raise GlintReach::Publishers::Error::TransientError, 'Missing image URN from LinkedIn.' if image_urn.blank?

    [image_urn, upload_url]
  rescue JSON::ParserError
    raise GlintReach::Publishers::Error::TransientError, 'Malformed initializeUpload response.'
  rescue Faraday::Error => e
    raise GlintReach::Publishers::Error::TransientError, e.message
  end

  def validated_upload_url!(raw)
    uri = URI.parse(raw.to_s)
    valid = uri.is_a?(URI::HTTPS) && uri.userinfo.blank? && uri.host.to_s.match?(ALLOWED_UPLOAD_HOSTS)
    raise GlintReach::Publishers::Error::TransientError, 'Untrusted upload URL returned by provider.' unless valid

    raw.to_s
  rescue URI::InvalidURIError
    raise GlintReach::Publishers::Error::TransientError, 'Invalid upload URL returned by provider.'
  end

  def put_image_bytes(asset, upload_url, token)
    response = asset.file.blob.open do |tempfile|
      http_connection(upload_url).put do |req|
        req.headers['Authorization'] = "Bearer #{token}"
        req.headers['Content-Type'] = asset.content_type
        req.body = tempfile.binmode.read
      end
    end
    classify_error!(response, stage: :upload) unless response.status.between?(200, 299)
  rescue Faraday::Error => e
    raise GlintReach::Publishers::Error::TransientError, e.message
  end

  def create_post(variant:, social_account:, image_urn:, publication:)
    response = post_payload(build_post_body(variant, social_account, image_urn), social_account.access_token)
    classify_error!(response, stage: :post) unless response.status.between?(200, 299)
    extract_result!(response, image_urn: image_urn, publication: publication)
  end

  def post_payload(body, token)
    http_connection(API_ORIGIN).post('/rest/posts') do |req|
      apply_headers(req, token, json: true)
      req.body = JSON.generate(body)
    end
  rescue Faraday::ConnectionFailed => e
    # Only safe to retry when TCP never connected; timeouts or mid-flight drops may have created the post.
    if e.wrapped_exception.is_a?(Errno::ECONNREFUSED) || e.wrapped_exception.is_a?(SocketError)
      raise GlintReach::Publishers::Error::TransientError, e.message
    end

    raise GlintReach::Publishers::Error::AmbiguousOutcome, e.message
  rescue Faraday::Error, Timeout::Error => e
    raise GlintReach::Publishers::Error::AmbiguousOutcome, e.message
  end

  def build_post_body(variant, social_account, image_urn)
    payload = {
      author: author_urn(social_account),
      commentary: compose_text(variant),
      visibility: visibility,
      distribution: { feedDistribution: 'MAIN_FEED', targetEntities: [], thirdPartyDistributionChannels: [] },
      lifecycleState: 'PUBLISHED'
    }
    if image_urn
      media = { id: image_urn }
      alt = variant.assets.first&.alt_text
      media[:altText] = alt if alt.present?
      payload[:content] = { media: media }
    end
    payload
  end

  def extract_result!(response, image_urn:, publication:)
    post_id = response.headers['x-restli-id'].to_s.strip
    if post_id.blank?
      raise GlintReach::Publishers::Error::AmbiguousOutcome.new(
        'LinkedIn did not return an x-restli-id header.', http_status: response.status
      )
    end

    GlintReach::Publishers::Result.new(
      external_post_id: post_id,
      external_post_url: "https://www.linkedin.com/feed/update/#{CGI.escape(post_id)}",
      metadata: {
        'http_status' => response.status,
        'api_version' => api_version,
        'visibility' => visibility,
        'image_urn' => image_urn,
        'publication_id' => publication.id
      }.compact
    )
  end

  def classify_error!(response, stage:)
    status = response.status
    case status
    when 401 then raise GlintReach::Publishers::Error::AuthExpired.new("LinkedIn #{stage} HTTP 401", http_status: status)
    when 403 then raise GlintReach::Publishers::Error::PermissionDenied.new("LinkedIn #{stage} HTTP 403", http_status: status)
    when 400, 422 then raise GlintReach::Publishers::Error::ValidationError.new("LinkedIn #{stage} HTTP #{status}", http_status: status)
    when 429
      raise GlintReach::Publishers::Error::RateLimited.new(
        'LinkedIn rate limit exceeded', http_status: status, retry_after: parse_retry_after(response.headers['retry-after'])
      )
    else
      raise GlintReach::Publishers::Error::TransientError.new("LinkedIn #{stage} HTTP #{status}", http_status: status)
    end
  end
end
