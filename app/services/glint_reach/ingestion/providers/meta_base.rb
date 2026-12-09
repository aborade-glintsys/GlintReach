# Shared Meta Graph API base for Facebook Page and Instagram Business comment ingestion & replies.
class GlintReach::Ingestion::Providers::MetaBase < GlintReach::Ingestion::Providers::Base
  API_BASE = 'https://graph.facebook.com'.freeze
  API_VERSION = ENV.fetch('GLINT_REACH_META_API_VERSION', 'v21.0')
  OPEN_TIMEOUT = 5
  READ_TIMEOUT = 15

  def supported? = true
  def reply_supported? = true

  def webhook_secret
    ENV['GLINT_REACH_META_WEBHOOK_SECRET'].presence ||
      InstallationConfig.find_by(name: 'GLINT_REACH_META_APP_SECRET')&.value.presence
  end

  def verify_webhook(headers:, raw_body:, secret: webhook_secret)
    return false if secret.blank? || raw_body.nil?

    provided = headers['X-Hub-Signature-256'] || headers['x-hub-signature-256']
    return false if provided.blank?

    provided_hex = provided.to_s.sub(/\Asha256=/i, '').strip
    expected_hex = OpenSSL::HMAC.hexdigest('SHA256', secret.to_s, raw_body.to_s)
    ActiveSupport::SecurityUtils.secure_compare(expected_hex, provided_hex)
  end

  private

  def http_client
    Faraday.new(url: API_BASE) do |f|
      f.options.open_timeout = OPEN_TIMEOUT
      f.options.timeout = READ_TIMEOUT
    end
  end

  def parse_json(raw)
    JSON.parse(raw.to_s)
  rescue JSON::ParserError
    {}
  end

  def parse_time(raw)
    raw.present? ? Time.zone.parse(raw.to_s) : nil
  rescue ArgumentError
    nil
  end

  def stale_interaction?(occurred_at, since)
    since.present? && occurred_at.present? && occurred_at <= since
  end
end
