require 'rails_helper'

# Optional live integration test against the real LinkedIn Posts API. Skipped by default:
#   GLINT_REACH_LIVE_PUBLISH=1 GLINT_REACH_LINKEDIN_ACCESS_TOKEN=... GLINT_REACH_LINKEDIN_MEMBER_ID=... \
#     ACTIVE_RECORD_ENCRYPTION_PRIMARY_KEY=... ACTIVE_RECORD_ENCRYPTION_DETERMINISTIC_KEY=... \
#     ACTIVE_RECORD_ENCRYPTION_KEY_DERIVATION_SALT=... \
#     bundle exec rspec spec/services/glint_reach/publishers/linkedin_live_spec.rb
# Publishes with visibility=CONNECTIONS by default to avoid spamming public feeds.
RSpec.describe GlintReach::Publishers::Linkedin, :live_publish do
  let(:token) { ENV.fetch('GLINT_REACH_LINKEDIN_ACCESS_TOKEN', nil) }
  let(:member_id) { ENV.fetch('GLINT_REACH_LINKEDIN_MEMBER_ID', nil) }

  before do
    unless ENV['GLINT_REACH_LIVE_PUBLISH'] == '1' && token.present? && member_id.present?
      skip 'set GLINT_REACH_LIVE_PUBLISH=1, GLINT_REACH_LINKEDIN_ACCESS_TOKEN and GLINT_REACH_LINKEDIN_MEMBER_ID to run'
    end
    WebMock.allow_net_connect!
  end

  after { WebMock.disable_net_connect!(allow_localhost: true) }

  it 'publishes a connections-only test post and returns an external post ID' do
    account = create(:account)
    admin = create(:user, account: account, role: :administrator)
    campaign = create(:glint_reach_campaign, account: account, created_by: admin, status: :active)
    item = create(:glint_reach_content_item, campaign: campaign)
    variant = create(:glint_reach_content_variant, content_item: item, platform: :linkedin,
                                                   body: "GlintReach integration test #{Time.current.utc.iso8601}")
    social = GlintReach::SocialAccount.create!(
      account: account, connected_by: admin, provider: 'linkedin', provider_account_id: member_id,
      display_name: 'Test Member', access_token: token, token_expires_at: 1.day.from_now,
      granted_scopes: %w[openid profile w_member_social]
    )
    publication = variant.publications.create!(social_account: social)

    result = with_modified_env(GLINT_REACH_LINKEDIN_VISIBILITY: 'CONNECTIONS') do
      described_class.new.publish(variant: variant, social_account: social, publication: publication)
    end

    expect(result.external_post_id).to be_present
    expect(result.external_post_url).to start_with('https://www.linkedin.com/feed/update/')
  end
end
