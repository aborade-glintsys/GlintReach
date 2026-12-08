require 'rails_helper'

RSpec.describe GlintReach::SyncMetricsJob do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:campaign) { create(:glint_reach_campaign, account: account, created_by: admin) }
  let(:item) { create(:glint_reach_content_item, campaign: campaign) }
  let(:variant) { create(:glint_reach_content_variant, content_item: item, platform: :linkedin) }
  let!(:publication) do
    variant.publications.create!(status: :published, external_post_id: 'urn:li:share:55', published_at: 1.day.ago)
  end

  before { account.enable_features!(:glint_reach) }

  it 'captures one daily snapshot per publication and upserts cleanly on duplicate runs' do
    day = Date.new(2026, 5, 15)
    described_class.perform_now(bucket_date: day)
    described_class.perform_now(bucket_date: day)

    expect(GlintReach::MetricSnapshot.where(publication_id: publication.id, bucket_date: day).count).to eq(1)
    snap = GlintReach::MetricSnapshot.last
    expect(snap).to have_attributes(availability: 'unavailable', metrics: {})
    expect(snap.source_note).to include('LinkedIn self-serve')
  end
end
