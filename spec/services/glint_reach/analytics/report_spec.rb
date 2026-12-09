require 'rails_helper'

RSpec.describe GlintReach::Analytics::Report do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:inbox) { create(:inbox, account: account) }
  let(:campaign) { create(:glint_reach_campaign, account: account, created_by: admin, name: 'Spring') }

  before { account.enable_features!(:glint_reach) }

  it 'returns nil (unavailable) for missing provider metrics and undefined rates on empty datasets' do
    result = described_class.new(account: account, params: { from: '2026-05-01', to: '2026-05-31', timezone: 'UTC' }).perform

    expect(result[:meta]).to include(attribution_model: 'first_touch', roi_available: false)
    expect(result[:social]).to include('tracked_link_clicks' => 0, 'impressions' => nil, 'reactions' => nil,
                                       'provider_metrics_status' => 'unavailable')
    expect(result[:engagement]).to include(attributed_conversations: 0, inbound_enquiries: 0,
                                           avg_first_response_seconds: nil, resolution_rate: nil)
    expect(result[:outcomes]).to include(total: 0, qualified_lead: 0, demo_booked: 0, conversion: 0)
  end

  it 'computes all three metric groups from persisted data and respects account isolation' do
    campaign.tracking_links.create!(created_by: admin, destination_url: 'https://acme.example', click_count: 14)
    item = create(:glint_reach_content_item, campaign: campaign, title: 'Launch post')
    variant = create(:glint_reach_content_variant, content_item: item, platform: :linkedin)
    pub = variant.publications.create!(status: :published, external_post_id: 'urn:li:share:1', published_at: Time.utc(2026, 5, 10, 12))
    GlintReach::MetricSnapshot.create!(
      publication: pub, bucket_date: Date.new(2026, 5, 11), captured_at: Time.utc(2026, 5, 11, 4),
      availability: :partial, metrics: { 'impressions' => 420, 'reactions' => 18 }
    )

    conv1 = create(:conversation, account: account, inbox: inbox, status: :open)
    conv2 = create(:conversation, account: account, inbox: inbox, status: :open)
    GlintReach::Attribution.create!(account: account, campaign: campaign, conversation: conv1, publication: pub,
                                    source: :tracked_link, confidence: :high, created_at: Time.utc(2026, 5, 10, 14))
    GlintReach::Attribution.create!(account: account, campaign: campaign, conversation: conv2,
                                    source: :utm_parameter, confidence: :medium, created_at: Time.utc(2026, 5, 10, 15))
    create(:message, account: account, inbox: inbox, conversation: conv1, message_type: :incoming, created_at: Time.utc(2026, 5, 10, 14, 5))
    create(:message, account: account, inbox: inbox, conversation: conv2, message_type: :incoming, created_at: Time.utc(2026, 5, 10, 15, 5))
    ReportingEvent.create!(account: account, conversation_id: conv1.id, name: 'first_response', value: 120.0)
    conv1.update!(status: :resolved)
    campaign.outcomes.create!(recorded_by: admin, conversation: conv1, kind: :demo_booked, occurred_at: Time.utc(2026, 5, 12, 10))

    # Other account's data must never bleed in.
    other_campaign = create(:glint_reach_campaign)
    other_campaign.tracking_links.create!(created_by: other_campaign.created_by, destination_url: 'https://other.example', click_count: 99)

    result = described_class.new(account: account, params: { from: '2026-05-01', to: '2026-05-31', timezone: 'UTC' }).perform

    expect(result[:social]).to include('tracked_link_clicks' => 14, 'published_posts' => 1, 'impressions' => 420,
                                       'reactions' => 18, 'shares' => nil, 'provider_metrics_status' => 'partial')
    expect(result[:engagement]).to include(attributed_conversations: 2, inbound_enquiries: 2,
                                           avg_first_response_seconds: 120.0, resolved_conversations: 1, resolution_rate: 0.5)
    expect(result[:outcomes]).to include(total: 1, demo_booked: 1, qualified_lead: 0, conversion: 0)
    expect(result[:campaigns][:payload].sole).to include(id: campaign.id, tracked_link_clicks: 14, attributed_conversations: 2)
    expect(result[:publications][:payload].sole).to include(id: pub.id, impressions: 420, shares: nil, attributed_conversations: 1)
  end

  it 'evaluates date boundaries in the requested explicit timezone' do
    # 2026-05-10 23:30 UTC is 2026-05-11 05:00 in Asia/Kolkata.
    conv = create(:conversation, account: account, inbox: inbox)
    GlintReach::Attribution.create!(account: account, campaign: campaign, conversation: conv,
                                    source: :tracked_link, confidence: :high, created_at: Time.utc(2026, 5, 10, 23, 30))

    kolkata = described_class.new(account: account, params: { from: '2026-05-11', to: '2026-05-11', timezone: 'Asia/Kolkata' }).perform
    utc = described_class.new(account: account, params: { from: '2026-05-11', to: '2026-05-11', timezone: 'UTC' }).perform

    expect(kolkata[:engagement][:attributed_conversations]).to eq(1)
    expect(utc[:engagement][:attributed_conversations]).to eq(0)
  end

  it 'rejects invalid timezones and ranges over 366 days' do
    expect { described_class.new(account: account, params: { timezone: 'Mars/Base' }) }
      .to raise_error(described_class::InvalidRange)
    expect { described_class.new(account: account, params: { from: '2025-01-01', to: '2026-06-01', timezone: 'UTC' }) }
      .to raise_error(described_class::InvalidRange)
  end
end
