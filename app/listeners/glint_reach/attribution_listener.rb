# Listens to Chatwoot CONVERSATION_CREATED events for GlintReach attribution and
# MESSAGE_CREATED events for two-way replies on synced social comment threads.
# No-op for accounts without the glint_reach feature flag.
class GlintReach::AttributionListener < BaseListener
  def conversation_created(event)
    conversation = event.data[:conversation]
    return if conversation.nil? || !conversation.account.feature_enabled?(:glint_reach)

    GlintReach::Attribution::Resolver.resolve(conversation)
  rescue StandardError => e
    ChatwootExceptionTracker.new(e, account: conversation&.account).capture_exception
  end

  def message_created(event)
    message = event.data[:message]
    return unless social_reply_candidate?(message)

    GlintReach::SendSocialReplyJob.perform_later(message.id)
  rescue StandardError => e
    ChatwootExceptionTracker.new(e, account: message&.account).capture_exception
  end

  private

  def social_reply_candidate?(message)
    outgoing_unsent_message?(message) && glint_reach_social_thread?(message)
  end

  def outgoing_unsent_message?(message)
    message.present? && message.outgoing? && !message.private? && message.source_id.blank?
  end

  def glint_reach_social_thread?(message)
    message.account&.feature_enabled?(:glint_reach) &&
      message.conversation&.additional_attributes&.dig('glint_reach_external_post_id').present?
  end
end
