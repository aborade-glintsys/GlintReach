module GlintReach::Ingestion::Providers
  REGISTRY = {
    'linkedin' => 'GlintReach::Ingestion::Providers::Linkedin',
    'facebook' => 'GlintReach::Ingestion::Providers::Facebook',
    'instagram' => 'GlintReach::Ingestion::Providers::Instagram',
    'x' => 'GlintReach::Ingestion::Providers::X'
  }.freeze

  def self.keys
    REGISTRY.keys
  end

  def self.build(provider)
    class_name = REGISTRY[provider.to_s]
    class_name ? class_name.constantize.new : GlintReach::Ingestion::Providers::Base.new
  end
end
