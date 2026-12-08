require 'rails_helper'

RSpec.describe GlintReach::Publication do
  let(:campaign) { create(:glint_reach_campaign) }
  let(:item) { create(:glint_reach_content_item, campaign: campaign) }
  let(:variant) { create(:glint_reach_content_variant, content_item: item, platform: :linkedin) }

  it 'derives account, campaign and provider from the variant' do
    pub = variant.publications.create!
    expect(pub).to have_attributes(account_id: campaign.account_id, campaign_id: campaign.id,
                                   provider: 'linkedin', status: 'queued')
  end

  it 'requires external_post_id when published' do
    pub = variant.publications.new(status: :published)
    expect(pub).not_to be_valid
    expect(pub.errors[:external_post_id]).to be_present
  end

  it 'enforces at most one published publication per variant at the DB level' do
    variant.publications.create!(status: :published, external_post_id: 'urn:li:share:1')
    expect do
      variant.publications.create!(status: :published, external_post_id: 'urn:li:share:2')
    end.to raise_error(ActiveRecord::RecordNotUnique)
  end

  it 'appends structured attempt history entries' do
    pub = variant.publications.create!(attempts: 1)
    pub.record_attempt!(started_at: 2.seconds.ago, outcome: 'failed', error_code: 'rate_limited', http_status: 429)
    pub.save!

    expect(pub.reload.attempt_history.sole).to include('attempt' => 1, 'outcome' => 'failed',
                                                       'error_code' => 'rate_limited', 'http_status' => 429)
  end
end
