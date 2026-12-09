require 'rails_helper'

RSpec.describe GlintReach::Ingestion::MessageBuilder do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:inbox) { create(:inbox, account: account) }
  let(:social_account) do
    GlintReach::SocialAccount.create!(
      account: account, connected_by: admin, inbox: inbox, provider: 'linkedin',
      provider_account_id: 'org-123', display_name: 'Acme Org', conversation_sync_enabled: true
    )
  end
  let(:campaign) { GlintReach::Campaign.create!(account: account, created_by: admin, name: 'Launch', objective: 'leads', status: :active) }
  let(:item) { GlintReach::ContentItem.create!(campaign: campaign, account: account, title: 'Post 1', content_type: 'post') }
  let(:variant) { GlintReach::ContentVariant.create!(content_item: item, account: account, platform: 'linkedin', body: 'Hello') }
  let!(:publication) do
    GlintReach::Publication.create!(
      account: account, campaign: campaign, content_variant: variant, social_account: social_account,
      provider: 'linkedin', status: :published, external_post_id: 'urn:li:share:999', published_at: Time.current
    )
  end
  let(:interaction) do
    GlintReach::Ingestion::Interaction.new(
      provider: 'linkedin', external_id: 'urn:li:comment:1', external_post_id: 'urn:li:share:999',
      author_external_id: 'urn:li:person:alice', author_name: 'Alice Prospect', body: 'Interested in a demo!'
    )
  end

  before { account.enable_features!(:glint_reach) }

  it 'creates Contact, Conversation, incoming Message, and high-confidence campaign Attribution' do
    msg = described_class.ingest(social_account: social_account, interaction: interaction)
    attribution = GlintReach::Attribution.find_by(conversation_id: msg.conversation_id)

    expect(msg).to have_attributes(message_type: 'incoming', source_id: 'urn:li:comment:1', content: 'Interested in a demo!')
    expect(msg.conversation.additional_attributes['glint_reach_external_post_id']).to eq('urn:li:share:999')
    expect(attribution).to have_attributes(
      campaign_id: campaign.id, publication_id: publication.id, source: 'verified_webhook', confidence: 'high'
    )
  end

  it 'deduplicates repeated ingestion of the same external_id' do
    first = described_class.ingest(social_account: social_account, interaction: interaction)
    second = described_class.ingest(social_account: social_account, interaction: interaction)

    expect(first).to be_persisted
    expect(second).to be_nil
    expect(Message.where(inbox_id: inbox.id, source_id: 'urn:li:comment:1').count).to eq(1)
  end

  it 'reuses the existing conversation thread for follow-up comments on the same post' do
    first = described_class.ingest(social_account: social_account, interaction: interaction)
    followup = GlintReach::Ingestion::Interaction.new(
      provider: 'linkedin', external_id: 'urn:li:comment:2', external_post_id: 'urn:li:share:999',
      author_external_id: 'urn:li:person:alice', author_name: 'Alice Prospect', body: 'When are you free?'
    )
    second = described_class.ingest(social_account: social_account, interaction: followup)

    expect(second.conversation_id).to eq(first.conversation_id)
    expect(Conversation.where(inbox_id: inbox.id).count).to eq(1)
  end

  it 'skips self-authored comments from the connected brand account' do
    own_reply = GlintReach::Ingestion::Interaction.new(
      provider: 'linkedin', external_id: 'urn:li:comment:self', external_post_id: 'urn:li:share:999',
      author_external_id: 'urn:li:organization:org-123', author_name: 'Our Brand', body: 'Thanks!'
    )

    expect(described_class.ingest(social_account: social_account, interaction: own_reply)).to be_nil
  end

  it 'never attributes to a publication belonging to another account' do
    other_account = create(:account)
    other_account.enable_features!(:glint_reach)
    other_admin = create(:user, account: other_account, role: :administrator)
    other_inbox = create(:inbox, account: other_account)
    other_sa = GlintReach::SocialAccount.create!(
      account: other_account, connected_by: other_admin, inbox: other_inbox, provider: 'linkedin',
      provider_account_id: 'org-other', display_name: 'Other Org', conversation_sync_enabled: true
    )

    msg = described_class.ingest(social_account: other_sa, interaction: interaction)
    expect(msg).to be_persisted
    expect(GlintReach::Attribution.find_by(conversation_id: msg.conversation_id)).to be_nil
  end
end
