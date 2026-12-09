# Provider returned 429 Too Many Requests (transient, bounded retry).
class GlintReach::Publishers::Error::RateLimited < GlintReach::Publishers::Error
  def retryable? = true
end
