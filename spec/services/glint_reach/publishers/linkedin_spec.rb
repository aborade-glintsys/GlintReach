require 'rails_helper'

RSpec.describe GlintReach::Publishers::Linkedin do
  let(:publisher) { described_class.new }
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:campaign) { create(:glint_reach_campaign, account: account, created_by: admin) }
  let(:item) { create(:glint_reach_content_item, campaign: campaign) }
  let(:variant) do
    create(:glint_reach_content_variant, content_item: item, platform: :linkedin,
                                         body: 'Hello LinkedIn', call_to_action: 'Read more', hashtags: ['launch'])
  end
  let(:social_account) do
    GlintReach::SocialAccount.create!(
      account: account, connected_by: admin, provider: 'linkedin',
      provider_account_id: 'member-42', display_name: 'Ada', access_token: 'li-tok',
      token_expires_at: 30.days.from_now, granted_scopes: %w[openid profile w_member_social]
    )
  end
  let(:publication) { variant.publications.create!(social_account: social_account) }

  before { allow(Chatwoot).to receive(:encryption_configured?).and_return(true) }

  it 'publishes a text post and extracts external_post_id from x-restli-id' do
    stub = stub_request(:post, 'https://api.linkedin.com/rest/posts')
           .with(headers: { 'Authorization' => 'Bearer li-tok', 'X-Restli-Protocol-Version' => '2.0.0' }) do |req|
             body = JSON.parse(req.body)
             body['author'] == 'urn:li:person:member-42' &&
               body['commentary'] == "Hello LinkedIn\n\nRead more\n\n#launch" &&
               body['visibility'] == 'PUBLIC'
           end
           .to_return(status: 201, headers: { 'x-restli-id' => 'urn:li:share:999' }, body: '')

    result = publisher.publish(variant: variant, social_account: social_account, publication: publication)

    expect(stub).to have_been_requested
    expect(result.external_post_id).to eq('urn:li:share:999')
    expect(result.external_post_url).to eq('https://www.linkedin.com/feed/update/urn%3Ali%3Ashare%3A999')
    expect(result.metadata).to include('http_status' => 201, 'visibility' => 'PUBLIC')
  end

  it 'respects GLINT_REACH_LINKEDIN_VISIBILITY=CONNECTIONS for test accounts' do
    stub_request(:post, 'https://api.linkedin.com/rest/posts')
      .with { |req| JSON.parse(req.body)['visibility'] == 'CONNECTIONS' }
      .to_return(status: 201, headers: { 'x-restli-id' => 'urn:li:share:777' })

    with_modified_env GLINT_REACH_LINKEDIN_VISIBILITY: 'CONNECTIONS' do
      result = publisher.publish(variant: variant, social_account: social_account, publication: publication)
      expect(result.metadata['visibility']).to eq('CONNECTIONS')
    end
  end

  it 'uploads an attached image via initializeUpload + PUT and attaches its URN to the post' do
    asset = campaign.assets.create!(uploaded_by: admin, upload: glint_reach_image_upload(format: 'png'), alt_text: 'Hero')
    GlintReach::VariantAsset.create!(content_variant: variant, asset: asset)

    stub_request(:post, 'https://api.linkedin.com/rest/images?action=initializeUpload')
      .to_return(status: 200, body: {
        value: { image: 'urn:li:image:img1', uploadUrl: 'https://www.linkedin.com/mediaUpload/img1' }
      }.to_json)
    put_stub = stub_request(:put, 'https://www.linkedin.com/mediaUpload/img1').to_return(status: 201)
    post_stub = stub_request(:post, 'https://api.linkedin.com/rest/posts')
                .with { |req| JSON.parse(req.body).dig('content', 'media') == { 'id' => 'urn:li:image:img1', 'altText' => 'Hero' } }
                .to_return(status: 201, headers: { 'x-restli-id' => 'urn:li:share:888' })

    result = publisher.publish(variant: variant.reload, social_account: social_account, publication: publication)
    expect(put_stub).to have_been_requested
    expect(post_stub).to have_been_requested
    expect(result.metadata['image_urn']).to eq('urn:li:image:img1')
  end

  it 'rejects untrusted uploadUrl hosts to prevent SSRF' do
    asset = campaign.assets.create!(uploaded_by: admin, upload: glint_reach_image_upload(format: 'png'))
    GlintReach::VariantAsset.create!(content_variant: variant, asset: asset)
    stub_request(:post, 'https://api.linkedin.com/rest/images?action=initializeUpload')
      .to_return(status: 200, body: { value: { image: 'urn:li:image:1', uploadUrl: 'http://169.254.169.254/latest' } }.to_json)

    expect { publisher.publish(variant: variant.reload, social_account: social_account, publication: publication) }
      .to raise_error(GlintReach::Publishers::Error::TransientError, /Untrusted upload URL/)
  end

  describe 'validation before HTTP' do
    it 'rejects text over 3,000 characters' do
      variant.update!(body: 'a' * 3_001)
      expect { publisher.validate(variant: variant, social_account: social_account) }
        .to raise_error(GlintReach::Publishers::Error::ValidationError, /3000/)
    end

    it 'rejects more than 1 image and unsupported WebP images' do
      webp = campaign.assets.create!(uploaded_by: admin, upload: glint_reach_image_upload(format: 'webp'))
      GlintReach::VariantAsset.create!(content_variant: variant, asset: webp)
      expect { publisher.validate(variant: variant.reload, social_account: social_account) }
        .to raise_error(GlintReach::Publishers::Error::ValidationError, /Unsupported image format/)

      variant.variant_assets.delete_all
      2.times do |i|
        a = campaign.assets.create!(uploaded_by: admin, upload: glint_reach_image_upload(format: 'png'))
        GlintReach::VariantAsset.create!(content_variant: variant, asset: a, position: i)
      end
      expect { publisher.validate(variant: variant.reload, social_account: social_account) }
        .to raise_error(GlintReach::Publishers::Error::ValidationError, /at most 1 image/)
    end

    it 'rejects expired tokens and missing w_member_social scope' do
      social_account.update!(token_expires_at: 1.minute.ago)
      expect { publisher.validate(variant: variant, social_account: social_account) }
        .to raise_error(GlintReach::Publishers::Error::AuthExpired)

      social_account.update!(token_expires_at: 10.days.from_now, granted_scopes: %w[openid profile])
      expect { publisher.validate(variant: variant, social_account: social_account) }
        .to raise_error(GlintReach::Publishers::Error::PermissionDenied)
    end
  end

  describe 'error classification' do
    {
      401 => GlintReach::Publishers::Error::AuthExpired,
      403 => GlintReach::Publishers::Error::PermissionDenied,
      400 => GlintReach::Publishers::Error::ValidationError,
      422 => GlintReach::Publishers::Error::ValidationError,
      429 => GlintReach::Publishers::Error::RateLimited,
      503 => GlintReach::Publishers::Error::TransientError
    }.each do |status, error_class|
      it "maps HTTP #{status} to #{error_class.name.demodulize}" do
        stub_request(:post, 'https://api.linkedin.com/rest/posts')
          .to_return(status: status, headers: { 'Retry-After' => '45' }, body: '{}')
        expect { publisher.publish(variant: variant, social_account: social_account, publication: publication) }
          .to raise_error(error_class)
      end
    end

    it 'maps read timeouts and missing x-restli-id on /rest/posts to AmbiguousOutcome (not retryable)' do
      stub_request(:post, 'https://api.linkedin.com/rest/posts').to_timeout
      expect { publisher.publish(variant: variant, social_account: social_account, publication: publication) }
        .to raise_error(GlintReach::Publishers::Error::AmbiguousOutcome)

      stub_request(:post, 'https://api.linkedin.com/rest/posts').to_return(status: 201, body: '')
      expect { publisher.publish(variant: variant, social_account: social_account, publication: publication) }
        .to raise_error(GlintReach::Publishers::Error::AmbiguousOutcome)
    end
  end
end
