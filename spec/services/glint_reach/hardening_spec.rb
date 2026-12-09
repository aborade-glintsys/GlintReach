require 'rails_helper'

RSpec.describe 'GlintReach production hardening', type: :request do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:inbox) { create(:inbox, account: account) }
  let(:headers) { admin.create_new_auth_token }

  it 'filters all GlintReach secrets from Rails parameter logs' do
    filter = ActiveSupport::ParameterFilter.new(Rails.application.config.filter_parameters)
    filtered = filter.filter(
      'access_token' => 'tok-1',
      'refresh_token' => 'ref-2',
      'client_secret' => 'sec-3',
      'attribution_webhook_secret' => 'whsec-4',
      'code_verifier' => 'pkce-5'
    )
    expect(filtered.values.uniq).to eq(['[FILTERED]'])
  end

  it 'disables cleanly via feature flag without disrupting existing Chatwoot conversations' do
    account.disable_features!(:glint_reach)

    %w[shell campaigns analytics social_providers social_accounts approvals].each do |endpoint|
      get "/api/v1/accounts/#{account.id}/glint_reach/#{endpoint}", headers: headers
      expect(response).to have_http_status(:forbidden), "Expected 403 for #{endpoint}, got #{response.status}"
    end

    # Existing Chatwoot conversation creation & inbox lookup continue to work cleanly.
    conv = create(:conversation, account: account, inbox: inbox,
                                 additional_attributes: { 'referer' => 'https://acme.example/?gr_campaign=1' })
    expect(GlintReach::Attribution::Resolver.resolve(conv)).to be_nil
    Current.account = account
    expect(ConversationFinder.new(admin, { status: 'all', glint_reach_campaign_id: 999 }).perform[:conversations].pluck(:id))
      .to include(conv.id)
  end

  it 'never polls revoked or expired social credentials in SyncMetricsJob' do
    account.enable_features!(:glint_reach)
    allow(Chatwoot).to receive(:encryption_configured?).and_return(true)
    social = GlintReach::SocialAccount.create!(
      account: account, connected_by: admin, provider: 'linkedin',
      provider_account_id: 'rev-1', display_name: 'Revoked', status: :revoked
    )
    campaign = create(:glint_reach_campaign, account: account, created_by: admin)
    item = create(:glint_reach_content_item, campaign: campaign)
    variant = create(:glint_reach_content_variant, content_item: item, platform: :linkedin)
    variant.publications.create!(status: :published, external_post_id: 'urn:li:share:9',
                                 social_account: social, published_at: 1.day.ago)

    spy_adapter = instance_double(GlintReach::Metrics::Providers::Base)
    allow(spy_adapter).to receive(:fetch_publication_metrics)

    GlintReach::SyncMetricsJob.perform_now(bucket_date: Date.current, provider_override: spy_adapter)
    expect(spy_adapter).not_to have_received(:fetch_publication_metrics)
  end
end
