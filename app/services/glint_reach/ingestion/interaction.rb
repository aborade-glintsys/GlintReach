# Normalized value object representing one inbound social interaction (comment or direct message)
# returned by any provider webhook or polling adapter.
class GlintReach::Ingestion::Interaction
  attr_reader :provider, :external_id, :external_post_id, :parent_external_id,
              :author_external_id, :author_name, :author_avatar_url, :body,
              :occurred_at, :kind, :raw_metadata

  def initialize(provider:, external_id:, **opts)
    @provider = provider.to_s
    @external_id = external_id.to_s
    @external_post_id = opts[:external_post_id].to_s
    @parent_external_id = opts[:parent_external_id]&.to_s.presence
    @author_external_id = opts[:author_external_id].to_s
    @body = opts[:body].to_s.strip
    assign_metadata(opts)
  end

  def valid?
    provider.present? && external_id.present? && author_external_id.present? && body.present?
  end

  private

  def assign_metadata(opts)
    @author_name = opts[:author_name].to_s.presence || "#{@provider.capitalize} user"
    @author_avatar_url = opts[:author_avatar_url]&.to_s.presence
    @occurred_at = opts[:occurred_at] || Time.current
    @kind = (opts[:kind] || :comment).to_sym
    @raw_metadata = (opts[:raw_metadata] || {}).stringify_keys
  end
end
