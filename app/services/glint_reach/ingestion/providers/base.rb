# Provider-neutral interface for pulling social interactions (comments / DMs) and posting replies.
# Subclasses declare the exact OAuth scopes required so ingestion stays safely dormant until
# platform app approval and scopes are granted.
class GlintReach::Ingestion::Providers::Base
  def supported?
    false
  end

  def reply_supported?
    false
  end

  def required_read_scopes
    []
  end

  def required_reply_scopes
    []
  end

  def webhook_secret
    nil
  end

  def verify_webhook(headers:, raw_body:, secret: webhook_secret)
    _ = [headers, raw_body, secret]
    false
  end

  def parse_webhook(payload:)
    _ = payload
    []
  end

  def fetch_interactions(publication:, social_account:, since: nil)
    _ = [publication, social_account, since]
    []
  end

  def send_reply(social_account:, external_post_id:, body:, parent_external_id: nil)
    _ = [social_account, external_post_id, body, parent_external_id]
    nil
  end
end
