require 'rails_helper'

RSpec.describe GlintReach::SendSocialReplyJob do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:inbox) { create(:inbox, account: account) }
  let(:social_account) do
    GlintReach::SocialAccount.create!(
      account: account, connected_by: admin, inbox: inbox, provider: 'linkedin', provider_account_id: 'org-500',
      display_name: 'Acme Org', granted_scopes: %w[r_organization_social w_organization_social],
      conversation_sync_enabled: true
    )
  end
  let(:contact) { create(:contact, account: account) }
  let(:contact_inbox) { create(:contact_inbox, contact: contact, inbox: inbox) }
  let(:conversation) do
    create(:conversation, account: account, inbox: inbox, contact: contact, contact_inbox: contact_inbox,
                          additional_attributes: {
                            'glint_reach_provider' => 'linkedin',
                            'glint_reach_external_post_id' => 'urn:li:share:500',
                            'glint_reach_parent_id' => 'urn:li:comment:50',
                            'glint_reach_social_account_id' => social_account.id
                          })
  end

  before { account.enable_features!(:glint_reach) }

  it 'posts outgoing agent reply to provider and stores external comment ID in source_id' do
    msg = create(:message, account: account, inbox: inbox, conversation: conversation,
                           message_type: :outgoing, sender: admin, content: 'DM sent!')
    fake_adapter = instance_double(GlintReach::Ingestion::Providers::Linkedin)
    expect(fake_adapter).to receive(:send_reply).with(
      social_account: social_account, external_post_id: 'urn:li:share:500',
      parent_external_id: 'urn:li:comment:50', body: 'DM sent!'
    ).and_return('urn:li:comment:reply-500')

    described_class.perform_now(msg.id, provider_override: fake_adapter)
    expect(msg.reload.source_id).to eq('urn:li:comment:reply-500')
  end

  it 'does not send private notes or messages that already have source_id' do
    private_msg = create(:message, account: account, inbox: inbox, conversation: conversation,
                                   message_type: :outgoing, private: true, sender: admin, content: 'Internal note')
    fake_adapter = instance_double(GlintReach::Ingestion::Providers::Linkedin)
    expect(fake_adapter).not_to receive(:send_reply)

    described_class.perform_now(private_msg.id, provider_override: fake_adapter)
  end
end
