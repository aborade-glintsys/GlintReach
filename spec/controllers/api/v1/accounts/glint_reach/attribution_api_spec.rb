require 'rails_helper'

RSpec.describe 'GlintReach Tracking Links & Attribution API', type: :request do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:inbox) { create(:inbox, account: account) }
  let(:campaign) { create(:glint_reach_campaign, account: account, created_by: admin, name: 'Q4 Launch') }
  let(:conversation) { create(:conversation, account: account, inbox: inbox) }
  let(:base) { "/api/v1/accounts/#{account.id}/glint_reach" }

  before do
    account.enable_features!(:glint_reach)
    create(:inbox_member, inbox: inbox, user: agent)
  end

  describe 'tracking links and public redirect' do
    it 'creates a tracked link, redirects with gr_tid + UTMs and increments click_count' do
      post "#{base}/campaigns/#{campaign.id}/tracking_links",
           params: { tracking_link: { destination_url: 'https://acme.example/offer', utm_source: 'linkedin', utm_campaign: 'q4' } },
           headers: admin.create_new_auth_token, as: :json

      expect(response).to have_http_status(:success)
      token = response.parsed_body['token']

      get "/glint_reach/l/#{token}"
      expect(response).to have_http_status(:found)
      expect(response.location).to include("gr_tid=#{token}", 'utm_source=linkedin', 'utm_campaign=q4')
      expect(GlintReach::TrackingLink.find_by!(token: token).click_count).to eq(1)
    end

    it 'rejects unsafe javascript URLs' do
      post "#{base}/campaigns/#{campaign.id}/tracking_links",
           params: { tracking_link: { destination_url: 'javascript:alert(1)' } },
           headers: admin.create_new_auth_token, as: :json
      expect(response).to have_http_status(:unprocessable_entity)
    end
  end

  describe 'conversation attribution visibility and tenant isolation' do
    let!(:attribution) do
      GlintReach::Attribution.create!(
        account: account, campaign: campaign, conversation: conversation,
        source: :tracked_link, confidence: :high, evidence: { 'utm_source' => 'linkedin' }
      )
    end

    it 'allows an authorized agent to view attribution without admin campaign link, and admins with it' do
      get "#{base}/conversations/#{conversation.display_id}/attribution", headers: agent.create_new_auth_token
      expect(response).to have_http_status(:success)
      expect(response.parsed_body).to include('can_open_campaign' => false)
      expect(response.parsed_body['attribution']).to include('source' => 'tracked_link', 'confidence' => 'high',
                                                             'campaign' => hash_including('name' => 'Q4 Launch'))

      get "#{base}/conversations/#{conversation.display_id}/attribution", headers: admin.create_new_auth_token
      expect(response.parsed_body['can_open_campaign']).to be(true)
    end

    it 'blocks agents from other accounts and returns 403 when flag is off' do
      outsider = create(:user, account: create(:account), role: :administrator)
      get "#{base}/conversations/#{conversation.display_id}/attribution", headers: outsider.create_new_auth_token
      expect(response).to have_http_status(:unauthorized)

      account.disable_features!(:glint_reach)
      get "#{base}/conversations/#{conversation.display_id}/attribution", headers: agent.create_new_auth_token
      expect(response).to have_http_status(:forbidden)
    end

    it 'lists attributions with filters and filters ConversationFinder by glint_reach_campaign_id' do
      unattributed = create(:conversation, account: account, inbox: inbox)
      get "#{base}/attributions", params: { campaign_id: campaign.id, source: 'tracked_link' }, headers: admin.create_new_auth_token
      expect(response.parsed_body['payload'].pluck('id')).to eq([attribution.id])

      Current.account = account
      result = ConversationFinder.new(admin, { status: 'all', glint_reach_campaign_id: campaign.id }).perform
      expect(result[:conversations].pluck(:id)).to eq([conversation.id])
      expect(result[:conversations].pluck(:id)).not_to include(unattributed.id)

      # Default ConversationFinder without the param still returns both conversations.
      all_result = ConversationFinder.new(admin, { status: 'all' }).perform
      expect(all_result[:conversations].pluck(:id)).to include(conversation.id, unattributed.id)
    end
  end
end
