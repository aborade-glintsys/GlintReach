# Provider-neutral error hierarchy for social publishing.
# `retryable?` controls bounded automatic retries; permanent and ambiguous errors are never retried automatically.
class GlintReach::Publishers::Error < StandardError
  attr_reader :http_status, :retry_after

  def initialize(message = nil, http_status: nil, retry_after: nil)
    @http_status = http_status
    @retry_after = retry_after
    super(message)
  end

  def code = self.class.name.demodulize.underscore
  def retryable? = false
  def ambiguous? = false
end
