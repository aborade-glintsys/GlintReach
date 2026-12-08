# Registry of platform publishers.
module GlintReach::Publishers
  REGISTRY = {
    'linkedin' => 'GlintReach::Publishers::Linkedin',
    'facebook' => 'GlintReach::Publishers::Facebook',
    'instagram' => 'GlintReach::Publishers::Instagram',
    'x' => 'GlintReach::Publishers::X',
    'tiktok' => 'GlintReach::Publishers::Tiktok'
  }.freeze

  class << self
    def available?(platform, _account = nil)
      REGISTRY.key?(platform.to_s)
    end

    def build(platform)
      class_name = REGISTRY[platform.to_s]
      return nil unless class_name

      class_name.constantize.new
    end
  end
end
