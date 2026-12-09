require 'rails_helper'

RSpec.describe 'GlintReach Social Webhooks', type: :request do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:inbox) { create(:inbox, account: account) }
  let(:social_account) do
    GlintReach::SocialAccount.create!(
      account: account, connected_by: admin, inbox: inbox, provider: 'linkedin',
      provider_account_id: 'org-888', display_name: 'Acme Org', conversation_sync_enabled: true
    )
  end
  let(:campaign) { GlintReach::Campaign.create!(account: account, created_by: admin, name: 'Launch', objective: 'leads', status: :active) }
  let(:item) { GlintReach::ContentItem.create!(campaign: campaign, account: account, title: 'Post 1', content_type: 'post') }
  let(:variant) { GlintReach::ContentVariant.create!(content_item: item, account: account, platform: 'linkedin', body: 'Hello') }
  let(:publication) do
    GlintReach::Publication.create!(
      account: account, campaign: campaign, content_variant: variant, social_account: social_account,
      provider: 'linkedin', status: :published, external_post_id: 'urn:li:share:888', published_at: Time.current
    )
  end
  let(:secret) { 'test-linkedin-webhook-secret' }
  let(:body) do
    {
      'object' => 'urn:li:share:888',
      'comment' => {
        '$URN' => 'urn:li:comment:wh-1',
        'actor' => 'urn:li:person:lead-1',
        'actorName' => 'Lead One',
        'object' => 'urn:li:share:888',
        'message' => { 'text' => 'Can I book a call?' }
      }
    }.to_json
  end

  before do
    account.enable_features!(:glint_reach)
    allow(ENV).to receive(:[]).and_call_original
    allow(ENV).to receive(:[]).with('GLINT_REACH_LINKEDIN_WEBHOOK_SECRET').and_return(secret)
  end

  it 'ingests verified LinkedIn comment webhooks into Chatwoot and attributes them' do
    expect(publication).to be_published
    sig = OpenSSL::HMAC.hexdigest('SHA256', secret, body)
    post '/glint_reach/webhooks/social/linkedin',
         params: body,
         headers: { 'CONTENT_TYPE' => 'application/json', 'X-LI-Signature' => "hmacsha256=#{sig}" }

    expect(response).to have_http_status(:ok)
    expect(response.parsed_body).to eq('received' => 1, 'ingested' => 1)
    msg = Message.find_by(inbox_id: inbox.id, source_id: 'urn:li:comment:wh-1')
    expect(msg).to be_present
    expect(GlintReach::Attribution.find_by(conversation_id: msg.conversation_id)&.campaign_id).to eq(campaign.id)
  end

  it 'rejects requests with invalid signature' do
    post '/glint_reach/webhooks/social/linkedin',
         params: body,
         headers: { 'CONTENT_TYPE' => 'application/json', 'X-LI-Signature' => 'invalid' }

    expect(response).to have_http_status(:unauthorized)
  end

  it 'returns 404 for unsupported providers' do
    post '/glint_reach/webhooks/social/unknown', params: body, headers: { 'CONTENT_TYPE' => 'application/json' }
    expect(response).to have_http_status(:not_found)
  end
end
