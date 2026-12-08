# Provider 5xx or connection failure before post creation (transient, bounded retry).
class GlintReach::Publishers::Error::TransientError < GlintReach::Publishers::Error
  def retryable? = true
end
