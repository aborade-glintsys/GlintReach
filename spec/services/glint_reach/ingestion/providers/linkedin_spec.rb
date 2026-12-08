require 'rails_helper'

RSpec.describe GlintReach::Ingestion::Providers::Linkedin do
  subject(:adapter) { described_class.new }

  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:social_account) do
    sa = GlintReach::SocialAccount.create!(
      account: account, connected_by: admin, provider: 'linkedin', provider_account_id: 'org-555',
      display_name: 'Acme Org', granted_scopes: %w[r_organization_social w_organization_social]
    )
    allow(sa).to receive(:access_token).and_return('li-token')
    sa
  end
  let(:publication) { instance_double(GlintReach::Publication, id: 10, external_post_id: 'urn:li:share:777') }

  it 'declares Community Management API scopes for read and reply' do
    expect(adapter.supported?).to be(true)
    expect(adapter.reply_supported?).to be(true)
    expect(adapter.required_read_scopes).to eq(%w[r_organization_social])
    expect(adapter.required_reply_scopes).to eq(%w[w_organization_social])
  end

  describe '#verify_webhook' do
    it 'verifies valid X-LI-Signature HMAC-SHA256 headers and rejects invalid ones' do
      body = '{"eventType":"COMMENT"}'
      sig = OpenSSL::HMAC.hexdigest('SHA256', 'my-secret', body)

      expect(adapter.verify_webhook(headers: { 'X-LI-Signature' => "hmacsha256=#{sig}" }, raw_body: body, secret: 'my-secret')).to be(true)
      expect(adapter.verify_webhook(headers: { 'X-LI-Signature' => 'bad' }, raw_body: body, secret: 'my-secret')).to be(false)
      expect(adapter.verify_webhook(headers: { 'X-LI-Signature' => sig }, raw_body: body, secret: nil)).to be(false)
    end
  end

  describe '#fetch_interactions' do
    let(:url) { 'https://api.linkedin.com/rest/socialActions/urn%3Ali%3Ashare%3A777/comments' }

    it 'parses LinkedIn comments and filters out comments older than since' do
      old_ms = (2.hours.ago.to_f * 1000).to_i
      new_ms = (5.minutes.ago.to_f * 1000).to_i
      payload = {
        'elements' => [
          { '$URN' => 'urn:li:comment:old', 'actor' => 'urn:li:person:1', 'message' => { 'text' => 'Old' },
            'created' => { 'time' => old_ms } },
          { '$URN' => 'urn:li:comment:new', 'actor' => 'urn:li:person:2', 'actorName' => 'Bob',
            'message' => { 'text' => 'New comment' }, 'created' => { 'time' => new_ms } }
        ]
      }
      stub_request(:get, url).to_return(status: 200, body: payload.to_json)

      results = adapter.fetch_interactions(publication: publication, social_account: social_account, since: 1.hour.ago)
      expect(results.map(&:external_id)).to eq(['urn:li:comment:new'])
      expect(results.first).to have_attributes(body: 'New comment', author_name: 'Bob')
    end

    it 'returns empty array safely on 403/429 without raising' do
      stub_request(:get, url).to_return(status: 403, body: '{"message":"Forbidden"}')
      expect(adapter.fetch_interactions(publication: publication, social_account: social_account)).to eq([])
    end
  end

  describe '#send_reply' do
    let(:url) { 'https://api.linkedin.com/rest/socialActions/urn%3Ali%3Ashare%3A777/comments' }

    it 'posts reply and returns x-restli-id' do
      stub_request(:post, url).to_return(status: 201, body: '{}', headers: { 'x-restli-id' => 'urn:li:comment:reply-1' })

      id = adapter.send_reply(social_account: social_account, external_post_id: 'urn:li:share:777',
                              parent_external_id: 'urn:li:comment:1', body: 'Happy to help!')
      expect(id).to eq('urn:li:comment:reply-1')
    end
  end
end
