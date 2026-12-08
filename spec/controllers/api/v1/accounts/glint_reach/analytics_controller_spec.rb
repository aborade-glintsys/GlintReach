require 'rails_helper'

RSpec.describe 'GlintReach Analytics & Outcomes API', type: :request do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:campaign) { create(:glint_reach_campaign, account: account, created_by: admin, name: 'Q4') }
  let(:base) { "/api/v1/accounts/#{account.id}/glint_reach" }
  let(:headers) { admin.create_new_auth_token }

  before { account.enable_features!(:glint_reach) }

  it 'returns analytics JSON and exports CSV scoped to Current.account' do
    campaign
    get "#{base}/analytics", params: { from: '2026-05-01', to: '2026-05-31', timezone: 'UTC' }, headers: headers
    expect(response).to have_http_status(:success)
    expect(response.parsed_body.keys).to include('meta', 'social', 'engagement', 'outcomes', 'campaigns', 'publications')

    get "#{base}/analytics/export", params: { from: '2026-05-01', to: '2026-05-31', timezone: 'UTC' }, headers: headers
    expect(response).to have_http_status(:success)
    expect(response.content_type).to include('text/csv')
    expect(response.body).to include('Q4', 'Unavailable')
  end

  it 'returns 422 for invalid date ranges' do
    get "#{base}/analytics", params: { from: '2026-05-10', to: '2026-05-01' }, headers: headers
    expect(response).to have_http_status(:unprocessable_entity)
  end

  it 'records and lists explicit business outcomes and enforces tenant isolation' do
    conv = create(:conversation, account: account, inbox: create(:inbox, account: account))
    post "#{base}/campaigns/#{campaign.id}/outcomes",
         params: { outcome: { kind: 'qualified_lead', conversation_display_id: conv.display_id, notes: 'SQL' } },
         headers: headers, as: :json
    expect(response).to have_http_status(:success)
    expect(response.parsed_body).to include('kind' => 'qualified_lead', 'conversation_display_id' => conv.display_id)

    get "#{base}/campaigns/#{campaign.id}/outcomes", headers: headers
    expect(response.parsed_body['payload'].size).to eq(1)

    other_campaign = create(:glint_reach_campaign)
    post "#{base}/campaigns/#{other_campaign.id}/outcomes",
         params: { outcome: { kind: 'conversion' } }, headers: headers, as: :json
    expect(response).to have_http_status(:not_found)
  end

  it 'enforces admin role and glint_reach feature flag' do
    get "#{base}/analytics", headers: agent.create_new_auth_token
    expect(response).to have_http_status(:unauthorized)

    account.disable_features!(:glint_reach)
    get "#{base}/analytics", headers: headers
    expect(response).to have_http_status(:forbidden)
  end
end
