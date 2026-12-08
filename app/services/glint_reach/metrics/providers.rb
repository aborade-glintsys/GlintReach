module GlintReach::Metrics::Providers
  REGISTRY = {
    'linkedin' => 'GlintReach::Metrics::Providers::Linkedin'
  }.freeze

  def self.build(provider)
    class_name = REGISTRY[provider.to_s]
    class_name ? class_name.constantize.new : GlintReach::Metrics::Providers::Base.new
  end
end
