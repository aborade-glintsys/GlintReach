require 'rails_helper'

RSpec.describe GlintReach::Attribution::Resolver do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:inbox) { create(:inbox, account: account) }
  let(:contact) { create(:contact, account: account) }
  let(:campaign) { create(:glint_reach_campaign, account: account, created_by: admin, name: 'Spring Launch') }

  before { account.enable_features!(:glint_reach) }

  def build_conversation(referer: nil, custom_attributes: {})
    create(:conversation, account: account, inbox: inbox, contact: contact,
                          additional_attributes: referer ? { 'referer' => referer } : {},
                          custom_attributes: custom_attributes)
  end

  it 'attributes with high confidence from a tracked link gr_tid in referer' do
    item = create(:glint_reach_content_item, campaign: campaign)
    variant = create(:glint_reach_content_variant, content_item: item, platform: :linkedin)
    link = campaign.tracking_links.create!(
      created_by: admin, content_variant: variant,
      destination_url: 'https://acme.example/spring', utm_source: 'linkedin', utm_campaign: 'spring'
    )
    conversation = build_conversation(referer: "https://acme.example/spring?gr_tid=#{link.token}&utm_source=linkedin")

    attribution = described_class.resolve(conversation)
    expect(attribution).to have_attributes(
      account_id: account.id, campaign_id: campaign.id, content_variant_id: variant.id,
      tracking_link_id: link.id, source: 'tracked_link', confidence: 'high', touch_model: 'first_touch'
    )
    expect(attribution.evidence).to include('referer_host' => 'acme.example', 'matched_token' => link.token, 'utm_source' => 'linkedin')
  end

  it 'attributes with medium confidence from gr_campaign referral parameter' do
    conversation = build_conversation(referer: "https://acme.example/?gr_campaign=#{campaign.id}")

    attribution = described_class.resolve(conversation)
    expect(attribution).to have_attributes(campaign_id: campaign.id, source: 'referral_param', confidence: 'medium')
  end

  it 'attributes from utm_campaign only when unambiguous and refuses to guess when ambiguous' do
    campaign
    conversation = build_conversation(referer: 'https://acme.example/?utm_campaign=spring%20launch')
    expect(described_class.resolve(conversation)).to have_attributes(campaign_id: campaign.id, source: 'utm_parameter', confidence: 'medium')

    # Second campaign with identical name makes utm_campaign ambiguous -> nil.
    create(:glint_reach_campaign, account: account, created_by: admin, name: 'Spring Launch')
    second_conv = build_conversation(referer: 'https://acme.example/?utm_campaign=spring%20launch')
    expect(described_class.resolve(second_conv)).to be_nil
  end

  it 'does not attribute when tracking evidence is missing' do
    conversation = build_conversation(referer: 'https://acme.example/pricing')
    expect(described_class.resolve(conversation)).to be_nil
  end

  it 'ignores tracking tokens and campaign IDs belonging to another account' do
    other_campaign = create(:glint_reach_campaign)
    other_link = other_campaign.tracking_links.create!(created_by: other_campaign.created_by, destination_url: 'https://other.example')
    conv1 = build_conversation(referer: "https://acme.example/?gr_tid=#{other_link.token}")
    conv2 = build_conversation(referer: "https://acme.example/?gr_campaign=#{other_campaign.id}")

    expect(described_class.resolve(conv1)).to be_nil
    expect(described_class.resolve(conv2)).to be_nil
  end

  it 'is idempotent and preserves first-touch attribution' do
    other = create(:glint_reach_campaign, account: account, created_by: admin, name: 'Other')
    conversation = build_conversation(referer: "https://acme.example/?gr_campaign=#{campaign.id}")
    first = described_class.resolve(conversation)

    conversation.update!(additional_attributes: { 'referer' => "https://acme.example/?gr_campaign=#{other.id}" })
    expect(described_class.resolve(conversation)).to eq(first)
    expect(GlintReach::Attribution.where(conversation_id: conversation.id).count).to eq(1)
  end

  it 'is a no-op when glint_reach feature is disabled' do
    account.disable_features!(:glint_reach)
    conversation = build_conversation(referer: "https://acme.example/?gr_campaign=#{campaign.id}")
    expect(described_class.resolve(conversation)).to be_nil
  end
end
