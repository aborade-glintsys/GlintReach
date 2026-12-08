# Idempotently ingests a normalized GlintReach::Ingestion::Interaction into standard Chatwoot
# Contact, ContactInbox, Conversation, and Message records and attaches first-touch GlintReach
# campaign attribution when matched to a published GlintReach::Publication.
class GlintReach::Ingestion::MessageBuilder
  def self.ingest(social_account:, interaction:, publication: nil)
    new(social_account: social_account, interaction: interaction, publication: publication).ingest
  end

  def initialize(social_account:, interaction:, publication: nil)
    @social_account = social_account
    @account = social_account.account
    @inbox = social_account.inbox
    @interaction = interaction
    @publication = publication
  end

  def ingest
    return nil unless eligible?
    return nil if duplicate_message? || self_authored?

    contact_inbox = find_or_create_contact_inbox
    conversation = find_or_create_conversation(contact_inbox)
    message = create_incoming_message(conversation, contact_inbox.contact)
    attach_attribution(conversation, contact_inbox.contact)
    message
  end

  private

  def eligible?
    @account&.feature_enabled?(:glint_reach) && @inbox.present? && @inbox.account_id == @account.id && @interaction&.valid?
  end

  def duplicate_message?
    Message.exists?(inbox_id: @inbox.id, source_id: @interaction.external_id)
  end

  def self_authored?
    actor = @interaction.author_external_id.to_s
    own_id = @social_account.provider_account_id.to_s
    return false if actor.blank? || own_id.blank?

    actor == own_id || actor.end_with?(":#{own_id}")
  end

  def find_or_create_contact_inbox
    source_id = "#{@interaction.provider}:#{@interaction.author_external_id}"
    existing = ContactInbox.find_by(inbox_id: @inbox.id, source_id: source_id)
    return existing if existing

    ActiveRecord::Base.transaction do
      contact = @account.contacts.create!(
        name: @interaction.author_name,
        additional_attributes: {
          'glint_reach_provider' => @interaction.provider,
          'glint_reach_external_id' => @interaction.author_external_id
        }
      )
      ContactInbox.create!(contact: contact, inbox: @inbox, source_id: source_id)
    end
  rescue ActiveRecord::RecordNotUnique
    ContactInbox.find_by!(inbox_id: @inbox.id, source_id: source_id)
  end

  def find_or_create_conversation(contact_inbox)
    existing = existing_thread_conversation(contact_inbox)
    return existing if existing

    Conversation.create!(
      account_id: @account.id,
      inbox_id: @inbox.id,
      contact_id: contact_inbox.contact_id,
      contact_inbox_id: contact_inbox.id,
      additional_attributes: conversation_attributes
    )
  end

  def existing_thread_conversation(contact_inbox)
    scope = Conversation.where(account_id: @account.id, inbox_id: @inbox.id, contact_inbox_id: contact_inbox.id)
    if @interaction.external_post_id.present?
      scope = scope.where("additional_attributes ->> 'glint_reach_external_post_id' = ?", @interaction.external_post_id)
    end
    scope.order(id: :desc).first
  end

  def conversation_attributes
    {
      'glint_reach_provider' => @interaction.provider,
      'glint_reach_external_post_id' => @interaction.external_post_id.presence,
      'glint_reach_parent_id' => @interaction.parent_external_id || @interaction.external_id,
      'glint_reach_social_account_id' => @social_account.id,
      'glint_reach_interaction_kind' => @interaction.kind.to_s
    }.compact
  end

  def create_incoming_message(conversation, contact)
    conversation.messages.create!(
      account_id: @account.id,
      inbox_id: @inbox.id,
      message_type: :incoming,
      sender: contact,
      content: @interaction.body,
      source_id: @interaction.external_id,
      content_attributes: {
        'glint_reach_external_post_id' => @interaction.external_post_id.presence,
        'glint_reach_parent_id' => @interaction.parent_external_id
      }.compact
    )
  end

  def attach_attribution(conversation, contact)
    pub = resolved_publication
    return if pub.nil? || GlintReach::Attribution.exists?(conversation_id: conversation.id)

    GlintReach::Attribution.create!(
      account: @account, campaign: pub.campaign, content_variant_id: pub.content_variant_id,
      publication_id: pub.id, conversation: conversation, contact_id: contact.id,
      touch_model: :first_touch, source: :verified_webhook, confidence: :high,
      evidence: attribution_evidence
    )
  rescue ActiveRecord::RecordNotUnique
    nil
  end

  def attribution_evidence
    {
      'provider' => @interaction.provider,
      'external_post_id' => @interaction.external_post_id,
      'external_interaction_id' => @interaction.external_id,
      'kind' => @interaction.kind.to_s
    }
  end

  def resolved_publication
    return @publication if @publication && @publication.account_id == @account.id
    return nil if @interaction.external_post_id.blank?

    GlintReach::Publication.find_by(
      account_id: @account.id,
      provider: @interaction.provider,
      external_post_id: @interaction.external_post_id
    )
  end
end
