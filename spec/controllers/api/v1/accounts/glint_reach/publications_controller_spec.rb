require 'rails_helper'

RSpec.describe 'GlintReach Publications & Retry API', type: :request do
  let(:account) { create(:account) }
  let(:author) { create(:user, account: account, role: :administrator) }
  let(:reviewer) { create(:user, account: account, role: :administrator) }
  let(:campaign) { create(:glint_reach_campaign, account: account, created_by: author, status: :active) }
  let(:item) { create(:glint_reach_content_item, campaign: campaign) }
  let(:variant) { create(:glint_reach_content_variant, content_item: item, platform: :linkedin, body: 'Launch day') }
  let(:base) { "/api/v1/accounts/#{account.id}/glint_reach/campaigns/#{campaign.id}/content_items/#{item.id}/variants/#{variant.id}" }
  let(:headers) { author.create_new_auth_token }
  let(:social_account) do
    GlintReach::SocialAccount.create!(
      account: account, connected_by: author, provider: 'linkedin',
      provider_account_id: 'mem-1', display_name: 'Ada', access_token: 'secret-tok',
      token_expires_at: 30.days.from_now, granted_scopes: %w[openid profile w_member_social]
    )
  end

  before do
    account.enable_features!(:glint_reach)
    allow(Chatwoot).to receive(:encryption_configured?).and_return(true)
    social_account
  end

  def fail_variant!(status: :failed, error_code: 'transient_error')
    GlintReach::Workflow.new(variant: variant, user: author).submit!
    GlintReach::Workflow.new(variant: variant, user: reviewer).review!(decision: 'approved')
    pub = variant.publications.create!(
      approval: variant.approvals.last, social_account: social_account,
      status: status, attempts: 1, error_code: error_code, error_message: 'Boom'
    )
    variant.update!(status: :failed)
    pub
  end

  it 'retries a failed publication, preserves history and queues PublishPublicationJob' do
    first = fail_variant!

    expect do
      post "#{base}/retry_publish", headers: headers, as: :json
    end.to have_enqueued_job(GlintReach::PublishPublicationJob)

    expect(response).to have_http_status(:success)
    expect(response.parsed_body['status']).to eq('publishing')
    expect(variant.publications.count).to eq(2)
    expect(first.reload).to be_failed

    get "#{base}/publications", headers: headers
    expect(response.parsed_body['payload'].size).to eq(2)
    expect(response.body).not_to include('secret-tok')
  end

  it 'requires explicit confirmation before retrying an ambiguous publication' do
    fail_variant!(status: :ambiguous, error_code: 'ambiguous_outcome')

    post "#{base}/retry_publish", headers: headers, as: :json
    expect(response).to have_http_status(:conflict)
    expect(response.parsed_body['error']).to include('Check the social network first')

    expect do
      post "#{base}/retry_publish", params: { confirm_ambiguous: true }, headers: headers, as: :json
    end.to have_enqueued_job(GlintReach::PublishPublicationJob)
    expect(response).to have_http_status(:success)
  end

  it 'rejects scheduling with a social account from another Chatwoot account' do
    other_account = create(:account)
    other_admin = create(:user, account: other_account, role: :administrator)
    foreign = GlintReach::SocialAccount.create!(
      account: other_account, connected_by: other_admin, provider: 'linkedin',
      provider_account_id: 'mem-2', display_name: 'Bob', access_token: 'tok-2',
      token_expires_at: 30.days.from_now
    )
    GlintReach::Workflow.new(variant: variant, user: author).submit!
    GlintReach::Workflow.new(variant: variant, user: reviewer).review!(decision: 'approved')
    at = 1.day.from_now.utc

    post "#{base}/schedule",
         params: { date: at.to_date.iso8601, time: '10:00', timezone: 'UTC', social_account_id: foreign.id },
         headers: headers, as: :json
    expect(response).to have_http_status(:conflict)
  end
end
