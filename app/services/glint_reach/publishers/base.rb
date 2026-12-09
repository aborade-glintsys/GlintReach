# Provider-neutral publishing contract. Adding a platform means subclassing Base and registering
# it in GlintReach::Publishers::REGISTRY.
class GlintReach::Publishers::Base
  HTTP_TIMEOUT = 20
  HTTP_OPEN_TIMEOUT = 5

  def key = raise(NotImplementedError)
  def supports_idempotency_key? = false
  def validate(variant:, social_account:) = raise(NotImplementedError)
  def publish(variant:, social_account:, publication:) = raise(NotImplementedError)
  def fetch_status(external_post_id:, social_account:) = raise(NotImplementedError)

  protected

  def compose_text(variant)
    parts = [variant.body.to_s.strip]
    parts << variant.call_to_action.to_s.strip if variant.call_to_action.present?
    parts << variant.hashtags.map { |tag| "##{tag}" }.join(' ') if variant.hashtags.present?
    parts.compact_blank.join("\n\n")
  end

  def http_connection(base_url)
    Faraday.new(url: base_url) do |conn|
      conn.options.timeout = HTTP_TIMEOUT
      conn.options.open_timeout = HTTP_OPEN_TIMEOUT
    end
  end

  def parse_retry_after(header)
    seconds = header.to_i
    seconds.positive? ? seconds.clamp(15, 900) : nil
  end
end
