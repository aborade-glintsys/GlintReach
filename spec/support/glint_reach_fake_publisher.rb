# Deterministic fake publisher for Phase 08 unit tests. Never makes network calls.
class GlintReachFakePublisher < GlintReach::Publishers::Base
  attr_reader :calls

  def initialize(outcomes: nil, validate_error: nil)
    super()
    @outcomes = Array(outcomes || [default_result])
    @validate_error = validate_error
    @calls = []
  end

  def key = 'linkedin'

  def validate(variant: nil, social_account: nil)
    raise @validate_error if @validate_error

    [variant, social_account].any? || true

    true
  end

  def publish(variant:, social_account:, publication:)
    @calls << { variant_id: variant.id, social_account_id: social_account.id, publication_id: publication.id }
    outcome = @outcomes.size > 1 ? @outcomes.shift : @outcomes.first
    raise outcome if outcome.is_a?(Exception)

    outcome
  end

  private

  def default_result
    GlintReach::Publishers::Result.new(
      external_post_id: 'urn:li:share:123456',
      external_post_url: 'https://www.linkedin.com/feed/update/urn%3Ali%3Ashare%3A123456',
      metadata: { 'http_status' => 201 }
    )
  end
end
