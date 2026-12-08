require 'rails_helper'

RSpec.describe GlintReach::Publishers::Runner do
  let(:account) { create(:account) }
  let(:author) { create(:user, account: account, role: :administrator) }
  let(:reviewer) { create(:user, account: account, role: :administrator) }
  let(:campaign) { create(:glint_reach_campaign, account: account, created_by: author, status: :active) }
  let(:item) { create(:glint_reach_content_item, campaign: campaign) }
  let(:variant) { create(:glint_reach_content_variant, content_item: item, platform: :linkedin, body: 'Ship it') }
  let(:social_account) do
    GlintReach::SocialAccount.create!(
      account: account, connected_by: author, provider: 'linkedin',
      provider_account_id: 'mem-1', display_name: 'Ada', access_token: 'li-tok',
      token_expires_at: 30.days.from_now, granted_scopes: %w[openid profile w_member_social]
    )
  end

  before do
    account.enable_features!(:glint_reach)
    allow(Chatwoot).to receive(:encryption_configured?).and_return(true)
    social_account
  end

  def create_dispatching_schedule
    workflow = GlintReach::Workflow.new(variant: variant, user: author)
    workflow.submit!
    GlintReach::Workflow.new(variant: variant, user: reviewer).review!(decision: 'approved')
    at = 1.hour.from_now.utc
    workflow.schedule!(date: at.to_date.iso8601, time: at.strftime('%H:%M'), timezone: 'UTC', social_account_id: social_account.id)
    variant.schedules.sole.tap { |s| s.update!(status: :dispatching, dispatch_started_at: Time.current, attempts: 1) }
  end

  it 'publishes successfully, records external_post_id and ignores duplicate job deliveries' do
    schedule = create_dispatching_schedule
    fake = GlintReachFakePublisher.new

    outcome = described_class.run_schedule(schedule.id, publisher: fake)
    expect(outcome).to be_nil
    expect(variant.reload).to be_published
    expect(schedule.reload).to be_dispatched
    expect(schedule.publication).to have_attributes(status: 'published', external_post_id: 'urn:li:share:123456', attempts: 1)

    # Duplicate delivery does not publish a second time.
    described_class.run_schedule(schedule.id, publisher: fake)
    expect(fake.calls.size).to eq(1)
  end

  it 'schedules bounded retries for transient errors and succeeds on retry' do
    schedule = create_dispatching_schedule
    ok = GlintReach::Publishers::Result.new(external_post_id: 'urn:li:share:ok', external_post_url: 'https://linkedin.com/p',
                                            metadata: { 'http_status' => 201 })
    fake = GlintReachFakePublisher.new(outcomes: [
                                         GlintReach::Publishers::Error::RateLimited.new('429', http_status: 429, retry_after: 30),
                                         ok
                                       ])

    retry_info = described_class.run_schedule(schedule.id, publisher: fake)
    expect(retry_info).to include(retry_in: 30)
    pub = schedule.reload.publication
    expect(pub).to have_attributes(status: 'queued', attempts: 1, error_code: 'rate_limited')

    final = described_class.run_publication(pub.id, publisher: fake)
    expect(final).to be_nil
    expect(pub.reload).to have_attributes(status: 'published', attempts: 2, external_post_id: 'urn:li:share:ok')
    expect(pub.attempt_history.pluck('outcome')).to eq(%w[retry_scheduled published])
  end

  it 'marks ambiguous timeouts as ambiguous without scheduling any automatic retry' do
    schedule = create_dispatching_schedule
    fake = GlintReachFakePublisher.new(outcomes: [GlintReach::Publishers::Error::AmbiguousOutcome.new('read timeout')])

    outcome = described_class.run_schedule(schedule.id, publisher: fake)
    expect(outcome).to be_nil
    expect(schedule.reload).to have_attributes(status: 'failed', error_code: 'ambiguous_outcome')
    expect(schedule.publication).to have_attributes(status: 'ambiguous', error_code: 'ambiguous_outcome')
    expect(variant.reload).to be_failed
  end

  it 'revokes the social account and clears tokens on HTTP 401 AuthExpired' do
    schedule = create_dispatching_schedule
    fake = GlintReachFakePublisher.new(outcomes: [GlintReach::Publishers::Error::AuthExpired.new('401', http_status: 401)])

    described_class.run_schedule(schedule.id, publisher: fake)
    expect(social_account.reload).to have_attributes(status: 'revoked', access_token: nil, last_error_code: 'revoked')
    expect(schedule.publication.reload).to have_attributes(status: 'failed', error_code: 'auth_expired')
  end

  it 'blocks publishing before HTTP if the content changed after approval' do
    schedule = create_dispatching_schedule
    GlintReach::ContentVariant.where(id: variant.id).update_all(body: 'Tampered') # rubocop:disable Rails/SkipsModelValidations
    fake = GlintReachFakePublisher.new

    described_class.run_schedule(schedule.id, publisher: fake)
    expect(fake.calls).to be_empty
    expect(schedule.reload.error_code).to eq('approval_invalid')
  end
end
