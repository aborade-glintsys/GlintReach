require 'rails_helper'

RSpec.describe GlintReach::SyncInteractionsJob do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:inbox) { create(:inbox, account: account) }
  let(:campaign) { GlintReach::Campaign.create!(account: account, created_by: admin, name: 'Launch', objective: 'leads', status: :active) }
  let(:item) { GlintReach::ContentItem.create!(campaign: campaign, account: account, title: 'Post 1', content_type: 'post') }
  let(:variant) { GlintReach::ContentVariant.create!(content_item: item, account: account, platform: 'linkedin', body: 'Hello') }

  before { account.enable_features!(:glint_reach) }

  it 'syncs comments and updates cursors when sync is enabled and scopes are granted' do
    sa = GlintReach::SocialAccount.create!(
      account: account, connected_by: admin, inbox: inbox, provider: 'linkedin', provider_account_id: 'org-101',
      display_name: 'Acme Org', granted_scopes: %w[w_member_social r_organization_social], conversation_sync_enabled: true
    )
    pub = GlintReach::Publication.create!(
      account: account, campaign: campaign, content_variant: variant, social_account: sa,
      provider: 'linkedin', status: :published, external_post_id: 'urn:li:share:101', published_at: 1.day.ago
    )
    interaction = GlintReach::Ingestion::Interaction.new(
      provider: 'linkedin', external_id: 'urn:li:comment:101', external_post_id: 'urn:li:share:101',
      author_external_id: 'urn:li:person:abc', author_name: 'Jane', body: 'How much?'
    )
    fake_adapter = instance_double(GlintReach::Ingestion::Providers::Linkedin, fetch_interactions: [interaction])

    described_class.perform_now(provider_override: fake_adapter)

    expect(Message.exists?(inbox_id: inbox.id, source_id: 'urn:li:comment:101')).to be(true)
    expect(pub.reload.last_interaction_synced_at).to be_present
    expect(sa.reload.last_interaction_synced_at).to be_present
  end

  it 'skips accounts that have sync disabled or missing required scopes' do
    sa_disabled = GlintReach::SocialAccount.create!(
      account: account, connected_by: admin, inbox: inbox, provider: 'linkedin', provider_account_id: 'org-dis',
      display_name: 'Disabled Org', granted_scopes: %w[r_organization_social], conversation_sync_enabled: false
    )
    sa_missing = GlintReach::SocialAccount.create!(
      account: account, connected_by: admin, inbox: inbox, provider: 'linkedin', provider_account_id: 'org-miss',
      display_name: 'Missing Org', granted_scopes: %w[w_member_social], conversation_sync_enabled: true
    )
    [sa_disabled, sa_missing].each_with_index do |sa, idx|
      ci = GlintReach::ContentItem.create!(campaign: campaign, account: account, title: "Skip #{idx}", content_type: 'post')
      cv = GlintReach::ContentVariant.create!(content_item: ci, account: account, platform: 'linkedin', body: 'Hello')
      GlintReach::Publication.create!(
        account: account, campaign: campaign, content_variant: cv, social_account: sa,
        provider: 'linkedin', status: :published, external_post_id: "urn:li:share:skip-#{idx}", published_at: 1.day.ago
      )
    end

    fake_adapter = instance_double(GlintReach::Ingestion::Providers::Linkedin)
    allow(GlintReach::Ingestion::Providers).to receive(:build).with('linkedin').and_return(fake_adapter)
    allow(fake_adapter).to receive_messages(supported?: true, required_read_scopes: %w[r_organization_social])
    expect(fake_adapter).not_to receive(:fetch_interactions)

    described_class.perform_now
  end
end
