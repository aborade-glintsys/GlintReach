require 'rails_helper'

RSpec.describe GlintReach::Ingestion::Providers do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:publication) { instance_double(GlintReach::Publication, id: 1, external_post_id: 'post-42') }

  def build_social(provider, scopes:)
    sa = GlintReach::SocialAccount.create!(
      account: account, connected_by: admin, provider: provider,
      provider_account_id: "#{provider}-acc", display_name: provider.capitalize, granted_scopes: scopes
    )
    allow(sa).to receive(:access_token).and_return("#{provider}-tok")
    sa
  end

  describe GlintReach::Ingestion::Providers::Facebook do
    subject(:adapter) { described_class.new }

    it 'verifies X-Hub-Signature-256 and parses Facebook feed comment webhooks' do
      payload = {
        'entry' => [{ 'changes' => [{ 'field' => 'feed', 'value' => {
          'item' => 'comment', 'comment_id' => 'fb-c1', 'post_id' => 'post-42',
          'from' => { 'id' => 'u1', 'name' => 'Sam' }, 'message' => 'Pricing?'
        } }] }]
      }
      raw = payload.to_json
      sig = OpenSSL::HMAC.hexdigest('SHA256', 'meta-sec', raw)

      expect(adapter.verify_webhook(headers: { 'X-Hub-Signature-256' => "sha256=#{sig}" }, raw_body: raw, secret: 'meta-sec')).to be(true)
      parsed = adapter.parse_webhook(payload: payload)
      expect(parsed.sole).to have_attributes(provider: 'facebook', external_id: 'fb-c1', external_post_id: 'post-42', body: 'Pricing?')
    end

    it 'fetches comments and sends replies via Graph API' do
      sa = build_social('facebook', scopes: %w[pages_manage_engagement])
      stub_request(:get, %r{graph\.facebook\.com/v21\.0/post-42/comments})
        .to_return(status: 200, body: { data: [{ id: 'c-1', message: 'Hi!', from: { id: 'u1', name: 'Sam' } }] }.to_json)
      stub_request(:post, 'https://graph.facebook.com/v21.0/c-1/comments')
        .to_return(status: 200, body: { id: 'c-reply-1' }.to_json)

      expect(adapter.fetch_interactions(publication: publication, social_account: sa).sole.external_id).to eq('c-1')
      expect(adapter.send_reply(social_account: sa, external_post_id: 'post-42', parent_external_id: 'c-1', body: 'Hello!')).to eq('c-reply-1')
    end
  end

  describe GlintReach::Ingestion::Providers::Instagram do
    subject(:adapter) { described_class.new }

    it 'parses Instagram comment webhooks and sends replies' do
      sa = build_social('instagram', scopes: %w[instagram_manage_comments])
      payload = {
        'entry' => [{ 'changes' => [{ 'field' => 'comments', 'value' => {
          'id' => 'ig-c1', 'text' => 'Love this!', 'media' => { 'id' => 'post-42' },
          'from' => { 'id' => 'igu1', 'username' => 'mia' }
        } }] }]
      }
      expect(adapter.parse_webhook(payload: payload).sole).to have_attributes(provider: 'instagram', external_id: 'ig-c1', body: 'Love this!')

      stub_request(:post, 'https://graph.facebook.com/v21.0/ig-c1/replies')
        .to_return(status: 200, body: { id: 'ig-r1' }.to_json)
      expect(adapter.send_reply(social_account: sa, external_post_id: 'post-42', parent_external_id: 'ig-c1', body: 'Thanks!')).to eq('ig-r1')
    end
  end

  describe GlintReach::Ingestion::Providers::X do
    subject(:adapter) { described_class.new }

    it 'fetches conversation replies and posts reply tweets' do
      sa = build_social('x', scopes: %w[tweet.read tweet.write])
      stub_request(:get, %r{api\.x\.com/2/tweets/search/recent})
        .to_return(status: 200, body: { data: [{ id: 'tw-2', author_id: 'u9', text: 'Tell me more' }] }.to_json)
      stub_request(:post, 'https://api.x.com/2/tweets')
        .to_return(status: 201, body: { data: { id: 'tw-3' } }.to_json)

      expect(adapter.fetch_interactions(publication: publication, social_account: sa).sole.external_id).to eq('tw-2')
      expect(adapter.send_reply(social_account: sa, external_post_id: 'post-42', parent_external_id: 'tw-2', body: 'Sure!')).to eq('tw-3')
    end
  end
end
