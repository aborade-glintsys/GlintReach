require 'rails_helper'

RSpec.describe GlintReach::Publishers do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:campaign) { GlintReach::Campaign.create!(account: account, created_by: admin, name: 'Launch', objective: 'leads', status: :active) }
  let(:item) { GlintReach::ContentItem.create!(campaign: campaign, account: account, title: 'Post 1', content_type: 'post') }
  let(:publication) { instance_double(GlintReach::Publication, id: 1) }

  def build_social(provider, scopes:, account_id: 'acc-1')
    sa = GlintReach::SocialAccount.create!(
      account: account, connected_by: admin, provider: provider,
      provider_account_id: account_id, display_name: "Acme #{provider}", granted_scopes: scopes
    )
    allow(sa).to receive(:access_token).and_return("#{provider}-tok")
    sa
  end

  it 'registers all five platform publishers' do
    expect(GlintReach::Publishers::REGISTRY.keys).to eq(%w[linkedin facebook instagram x tiktok])
  end

  it 'publishes a text post to Facebook Page' do
    sa = build_social('facebook', scopes: %w[pages_manage_posts], account_id: 'pg-1')
    variant = GlintReach::ContentVariant.create!(content_item: item, account: account, platform: 'facebook', body: 'Hello FB')
    stub_request(:post, 'https://graph.facebook.com/v21.0/pg-1/feed')
      .to_return(status: 200, body: { id: 'pg-1_999' }.to_json)

    result = GlintReach::Publishers::Facebook.new.publish(variant: variant, social_account: sa, publication: publication)
    expect(result.external_post_id).to eq('pg-1_999')
    expect(result.external_post_url).to eq('https://www.facebook.com/pg-1_999')
  end

  it 'publishes a text tweet to X and enforces 280-char limit' do
    sa = build_social('x', scopes: %w[tweet.write], account_id: 'u-1')
    variant = GlintReach::ContentVariant.create!(content_item: item, account: account, platform: 'x', body: 'Hello X!')
    stub_request(:post, 'https://api.x.com/2/tweets')
      .to_return(status: 201, body: { data: { id: 'tw-123' } }.to_json)

    result = GlintReach::Publishers::X.new.publish(variant: variant, social_account: sa, publication: publication)
    expect(result.external_post_id).to eq('tw-123')

    long_variant = GlintReach::ContentVariant.create!(content_item: item, account: account, platform: 'facebook', body: 'a' * 300)
    expect do
      GlintReach::Publishers::X.new.validate(variant: long_variant, social_account: sa)
    end.to raise_error(GlintReach::Publishers::Error::ValidationError)
  end

  it 'requires an image asset for Instagram and TikTok validation' do
    ig_sa = build_social('instagram', scopes: %w[instagram_content_publish], account_id: 'ig-1')
    tt_sa = build_social('tiktok', scopes: %w[video.publish], account_id: 'tt-1')
    ig_variant = GlintReach::ContentVariant.create!(content_item: item, account: account, platform: 'instagram', body: 'Photo caption')
    tt_variant = GlintReach::ContentVariant.create!(content_item: item, account: account, platform: 'tiktok', body: 'Photo caption')

    expect do
      GlintReach::Publishers::Instagram.new.validate(variant: ig_variant, social_account: ig_sa)
    end.to raise_error(GlintReach::Publishers::Error::ValidationError, /image asset is required/i)
    expect do
      GlintReach::Publishers::Tiktok.new.validate(variant: tt_variant, social_account: tt_sa)
    end.to raise_error(GlintReach::Publishers::Error::ValidationError, /image asset is required/i)
  end
end
