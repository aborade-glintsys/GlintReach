# Registry of platform publishers. Only LinkedIn (personal member profiles) is enabled in Phase 08;
# other platforms remain unimplemented until LinkedIn passes its acceptance criteria.
module GlintReach::Publishers
  REGISTRY = {
    'linkedin' => 'GlintReach::Publishers::Linkedin'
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
