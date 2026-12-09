require 'rails_helper'

RSpec.describe GlintReach::Social::Providers do
  before do
    InstallationConfig.where(name: 'GLINT_REACH_META_APP_ID').first_or_create!(value: 'meta-id')
    InstallationConfig.where(name: 'GLINT_REACH_META_APP_SECRET').first_or_create!(value: 'meta-secret')
    InstallationConfig.where(name: 'GLINT_REACH_X_CLIENT_ID').first_or_create!(value: 'x-id')
    InstallationConfig.where(name: 'GLINT_REACH_X_CLIENT_SECRET').first_or_create!(value: 'x-secret')
    InstallationConfig.where(name: 'GLINT_REACH_TIKTOK_CLIENT_KEY').first_or_create!(value: 'tt-key')
    InstallationConfig.where(name: 'GLINT_REACH_TIKTOK_CLIENT_SECRET').first_or_create!(value: 'tt-secret')
  end

  it 'registers all five supported providers in GlintReach::Social::Providers' do
    expect(described_class.keys).to eq(%w[linkedin facebook instagram x tiktok])
  end

  describe GlintReach::Social::Providers::Facebook do
    subject(:provider) { described_class.new }

    it 'builds authorize URL, exchanges code, and fetches Facebook Page identity' do
      url = provider.authorize_url(state: 'st', code_challenge: 'cc', redirect_uri: 'https://app.test/cb')
      expect(url).to include('www.facebook.com/v21.0/dialog/oauth', 'client_id=meta-id', 'pages_manage_posts')

      stub_request(:get, %r{graph\.facebook\.com/v21\.0/oauth/access_token})
        .to_return(status: 200, body: { access_token: 'fb-tok', expires_in: 5_184_000 }.to_json)
      token_set = provider.exchange_code(code: 'c1', code_verifier: 'v1', redirect_uri: 'https://app.test/cb')
      expect(token_set.access_token).to eq('fb-tok')

      stub_request(:get, %r{graph\.facebook\.com/v21\.0/me/accounts})
        .to_return(status: 200, body: { data: [{ id: 'pg-1', name: 'Acme Page', link: 'https://fb.com/acme' }] }.to_json)
      identity = provider.fetch_identity(access_token: 'fb-tok')
      expect(identity).to have_attributes(provider_account_id: 'pg-1', provider_account_type: 'page', display_name: 'Acme Page')
    end
  end

  describe GlintReach::Social::Providers::Instagram do
    subject(:provider) { described_class.new }

    it 'discovers linked Instagram Business account via /me/accounts' do
      stub_request(:get, %r{graph\.facebook\.com/v21\.0/me/accounts})
        .to_return(status: 200, body: {
          data: [{ id: 'pg-1', instagram_business_account: { id: 'ig-42', username: 'acme_ig', name: 'Acme IG' } }]
        }.to_json)

      identity = provider.fetch_identity(access_token: 'fb-tok')
      expect(identity).to have_attributes(
        provider_account_id: 'ig-42', provider_account_type: 'business', display_name: 'Acme IG',
        profile_url: 'https://www.instagram.com/acme_ig'
      )
    end
  end

  describe GlintReach::Social::Providers::X do
    subject(:provider) { described_class.new }

    it 'builds PKCE authorize URL, exchanges code, and fetches X user identity' do
      url = provider.authorize_url(state: 'st', code_challenge: 'cc', redirect_uri: 'https://app.test/cb')
      expect(url).to include('twitter.com/i/oauth2/authorize', 'code_challenge=cc')

      stub_request(:post, 'https://api.x.com/2/oauth2/token')
        .to_return(status: 200, body: { access_token: 'x-tok', refresh_token: 'x-ref', expires_in: 7200,
                                        scope: 'tweet.read tweet.write users.read offline.access' }.to_json)
      token_set = provider.exchange_code(code: 'c1', code_verifier: 'v1', redirect_uri: 'https://app.test/cb')
      expect(token_set).to have_attributes(access_token: 'x-tok', refresh_token: 'x-ref')

      stub_request(:get, %r{api\.x\.com/2/users/me})
        .to_return(status: 200, body: { data: { id: 'u-99', username: 'acme', name: 'Acme X' } }.to_json)
      identity = provider.fetch_identity(access_token: 'x-tok')
      expect(identity).to have_attributes(provider_account_id: 'u-99', display_name: 'Acme X', profile_url: 'https://x.com/acme')
    end
  end

  describe GlintReach::Social::Providers::Tiktok do
    subject(:provider) { described_class.new }

    it 'builds PKCE authorize URL, exchanges code, and fetches TikTok creator identity' do
      url = provider.authorize_url(state: 'st', code_challenge: 'cc', redirect_uri: 'https://app.test/cb')
      expect(url).to include('www.tiktok.com/v2/auth/authorize/', 'client_key=tt-key')

      stub_request(:post, 'https://open.tiktokapis.com/v2/oauth/token/')
        .to_return(status: 200, body: { access_token: 'tt-tok', refresh_token: 'tt-ref', expires_in: 86_400,
                                        scope: 'user.info.basic,video.publish' }.to_json)
      token_set = provider.exchange_code(code: 'c1', code_verifier: 'v1', redirect_uri: 'https://app.test/cb')
      expect(token_set.access_token).to eq('tt-tok')

      stub_request(:get, %r{open\.tiktokapis\.com/v2/user/info/})
        .to_return(status: 200, body: { data: { user: { open_id: 'open-7', display_name: 'Acme TikTok' } } }.to_json)
      identity = provider.fetch_identity(access_token: 'tt-tok')
      expect(identity).to have_attributes(provider_account_id: 'open-7', provider_account_type: 'creator', display_name: 'Acme TikTok')
    end
  end
end
