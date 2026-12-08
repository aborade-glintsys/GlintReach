require 'rails_helper'

RSpec.describe 'GlintReach Attribution Webhooks', type: :request do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:campaign) { create(:glint_reach_campaign, account: account, created_by: admin) }
  let(:conversation) { create(:conversation, account: account, inbox: create(:inbox, account: account)) }
  let(:secret) { 'whsec_test_secret_12345' }
  let(:path) { "/glint_reach/webhooks/attribution/#{account.id}" }

  before do
    account.enable_features!(:glint_reach)
    create(:glint_reach_brand_profile, account: account, attribution_webhook_secret: secret)
  end

  def signed_headers(body, timestamp: Time.current.to_i.to_s, key: secret)
    sig = "sha256=#{OpenSSL::HMAC.hexdigest('SHA256', key, "#{timestamp}.#{body}")}"
    { 'CONTENT_TYPE' => 'application/json', 'X-GlintReach-Timestamp' => timestamp, 'X-GlintReach-Signature' => sig }
  end

  it 'records a verified_webhook attribution and deduplicates replayed external_event_id' do
    body = { external_event_id: 'evt-1', conversation_display_id: conversation.display_id, campaign_id: campaign.id }.to_json

    post path, params: body, headers: signed_headers(body)
    expect(response).to have_http_status(:created)
    attr = GlintReach::Attribution.last
    expect(attr).to have_attributes(campaign_id: campaign.id, conversation_id: conversation.id,
                                    source: 'verified_webhook', confidence: 'high', external_event_id: 'evt-1')

    post path, params: body, headers: signed_headers(body)
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body['status']).to eq('duplicate')
    expect(GlintReach::Attribution.count).to eq(1)
  end

  it 'rejects invalid signatures and stale timestamps' do
    body = { external_event_id: 'evt-2', conversation_display_id: conversation.display_id, campaign_id: campaign.id }.to_json

    post path, params: body, headers: signed_headers(body, key: 'wrong-secret')
    expect(response).to have_http_status(:unauthorized)

    post path, params: body, headers: signed_headers(body, timestamp: 10.minutes.ago.to_i.to_s)
    expect(response).to have_http_status(:unauthorized)
    expect(GlintReach::Attribution.count).to eq(0)
  end

  it 'rejects cross-account campaigns with 404' do
    other_campaign = create(:glint_reach_campaign)
    body = { external_event_id: 'evt-3', conversation_display_id: conversation.display_id, campaign_id: other_campaign.id }.to_json

    post path, params: body, headers: signed_headers(body)
    expect(response).to have_http_status(:not_found)
  end
end
