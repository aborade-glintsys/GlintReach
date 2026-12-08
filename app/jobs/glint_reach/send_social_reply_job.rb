# Dispatches an agent's outgoing Chatwoot message back to the originating social post comment thread
# when the linked GlintReach::SocialAccount has conversation_sync_enabled and required reply scopes.
# Stores the returned external comment ID on message.source_id to prevent echo duplication on next sync.
class GlintReach::SendSocialReplyJob < ApplicationJob
  queue_as :medium

  def perform(message_id, provider_override: nil)
    message = Message.includes(:conversation, :account).find_by(id: message_id)
    return unless eligible_message?(message)

    attrs = message.conversation.additional_attributes || {}
    social_account = GlintReach::SocialAccount.find_by(
      id: attrs['glint_reach_social_account_id'], account_id: message.account_id
    )
    return unless eligible_social_account?(social_account, provider_override)

    adapter = provider_override || social_account.ingestion_adapter
    external_id = adapter.send_reply(
      social_account: social_account,
      external_post_id: attrs['glint_reach_external_post_id'],
      parent_external_id: attrs['glint_reach_parent_id'],
      body: message.content
    )
    return if external_id.blank?

    message.update_column(:source_id, external_id.to_s) # rubocop:disable Rails/SkipsModelValidations
  end

  private

  def eligible_message?(message)
    outgoing_unsent?(message) && message.account&.feature_enabled?(:glint_reach) && social_thread?(message.conversation)
  end

  def outgoing_unsent?(message)
    message.present? && message.outgoing? && !message.private? && message.source_id.blank? && message.content.present?
  end

  def social_thread?(conversation)
    attrs = conversation&.additional_attributes || {}
    attrs['glint_reach_external_post_id'].present? && attrs['glint_reach_social_account_id'].present?
  end

  def eligible_social_account?(social_account, provider_override)
    return false unless social_account&.connected? && !social_account.token_expired? && social_account.conversation_sync_enabled?

    provider_override.present? || social_account.reply_ready?
  end
end
