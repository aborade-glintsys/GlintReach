# Verifies HMAC-SHA256 signatures and enforces a +/- 5-minute timestamp window for inbound
# GlintReach attribution webhooks. Uses constant-time signature comparison.
class GlintReach::Attribution::WebhookVerifier
  MAX_CLOCK_SKEW = 5.minutes

  def self.valid?(account:, raw_body:, timestamp:, signature:)
    new(account: account, raw_body: raw_body, timestamp: timestamp, signature: signature).valid?
  end

  def self.secret_for(account)
    account.glint_reach_brand_profile&.attribution_webhook_secret.presence ||
      ENV.fetch('GLINT_REACH_ATTRIBUTION_WEBHOOK_SECRET', nil).presence
  end

  def initialize(account:, raw_body:, timestamp:, signature:)
    @account = account
    @raw_body = raw_body.to_s
    @timestamp = timestamp.to_s.strip
    @signature = signature.to_s.strip
  end

  def valid?
    secret = self.class.secret_for(@account)
    return false if secret.blank? || !fresh_timestamp? || @signature.blank?

    expected = "sha256=#{OpenSSL::HMAC.hexdigest('SHA256', secret, "#{@timestamp}.#{@raw_body}")}"
    ActiveSupport::SecurityUtils.secure_compare(expected, @signature)
  end

  private

  def fresh_timestamp?
    return false unless @timestamp.match?(/\A\d+\z/)

    (Time.current.to_i - @timestamp.to_i).abs <= MAX_CLOCK_SKEW.to_i
  end
end
