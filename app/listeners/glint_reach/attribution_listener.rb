# Listens to Chatwoot CONVERSATION_CREATED events and runs GlintReach::Attribution::Resolver.
# No-op for accounts without the glint_reach feature flag.
class GlintReach::AttributionListener < BaseListener
  def conversation_created(event)
    conversation = event.data[:conversation]
    return if conversation.nil? || !conversation.account.feature_enabled?(:glint_reach)

    GlintReach::Attribution::Resolver.resolve(conversation)
  rescue StandardError => e
    ChatwootExceptionTracker.new(e, account: conversation&.account).capture_exception
  end
end
