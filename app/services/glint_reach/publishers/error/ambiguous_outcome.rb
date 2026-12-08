# Timeout or missing confirmation after POST was sent; do not auto-retry.
class GlintReach::Publishers::Error::AmbiguousOutcome < GlintReach::Publishers::Error
  def ambiguous? = true
end
