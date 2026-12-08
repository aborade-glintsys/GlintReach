# Resolves a first-touch GlintReach::Attribution for a Chatwoot conversation from explicit,
# observable signals only. Scoped strictly to conversation.account_id; never guesses when evidence
# is absent or ambiguous.
class GlintReach::Attribution::Resolver
  UTM_KEYS = %w[utm_source utm_medium utm_campaign utm_content].freeze

  def self.resolve(conversation)
    new(conversation).resolve
  end

  def initialize(conversation)
    @conversation = conversation
    @account = conversation.account
  end

  def resolve
    return nil unless @account&.feature_enabled?(:glint_reach)
    return existing_attribution if existing_attribution

    signals = extract_signals
    match = match_tracked_link(signals) || match_referral_param(signals) || match_utm_campaign(signals)
    return nil unless match

    create_attribution(match, signals)
  end

  private

  def existing_attribution
    @existing_attribution ||= GlintReach::Attribution.find_by(conversation_id: @conversation.id)
  end

  def extract_signals
    referer_uri = parse_referer(@conversation.additional_attributes&.dig('referer'))
    merged = merged_signal_params(referer_uri)
    {
      referer_host: referer_uri&.host,
      gr_tid: clean_signal(merged['gr_tid']),
      gr_campaign: clean_signal(merged['gr_campaign']),
      utms: UTM_KEYS.index_with { |k| clean_signal(merged[k]) }.compact
    }
  end

  def merged_signal_params(referer_uri)
    base = (@conversation.custom_attributes || {}).transform_keys(&:to_s)
    return base unless referer_uri

    base.merge(URI.decode_www_form(referer_uri.query.to_s).to_h)
  end

  def clean_signal(value)
    value.to_s.strip.presence
  end

  def parse_referer(raw)
    return nil if raw.blank?

    uri = URI.parse(raw.to_s.strip)
    uri.is_a?(URI::HTTP) ? uri : nil
  rescue URI::InvalidURIError
    nil
  end

  def match_tracked_link(signals)
    return nil if signals[:gr_tid].blank?

    link = GlintReach::TrackingLink.find_by(account_id: @account.id, token: signals[:gr_tid])
    return nil unless link

    { campaign: link.campaign, content_variant_id: link.content_variant_id, publication_id: link.publication_id,
      tracking_link: link, source: :tracked_link, confidence: :high }
  end

  def match_referral_param(signals)
    return nil unless signals[:gr_campaign]&.match?(/\A\d+\z/)

    campaign = @account.glint_reach_campaigns.find_by(id: signals[:gr_campaign].to_i)
    return nil unless campaign

    { campaign: campaign, source: :referral_param, confidence: :medium }
  end

  def match_utm_campaign(signals)
    utm_campaign = signals.dig(:utms, 'utm_campaign')
    return nil if utm_campaign.blank?

    campaign = unambiguous_utm_campaign(utm_campaign)
    return nil unless campaign

    { campaign: campaign, source: :utm_parameter, confidence: :medium }
  end

  # Only attributes by utm_campaign when exactly one campaign in this account matches.
  def unambiguous_utm_campaign(utm_campaign)
    link_campaign_ids = GlintReach::TrackingLink.where(account_id: @account.id)
                                                .where('LOWER(utm_campaign) = ?', utm_campaign.downcase)
                                                .distinct.pluck(:campaign_id)
    return @account.glint_reach_campaigns.find_by(id: link_campaign_ids.first) if link_campaign_ids.size == 1
    return nil if link_campaign_ids.size > 1

    named = @account.glint_reach_campaigns.where('LOWER(name) = ?', utm_campaign.downcase).limit(2).to_a
    named.size == 1 ? named.first : nil
  end

  def create_attribution(match, signals)
    GlintReach::Attribution.create!(
      account: @account, campaign: match[:campaign],
      content_variant_id: match[:content_variant_id], publication_id: match[:publication_id],
      tracking_link: match[:tracking_link], conversation: @conversation, contact_id: @conversation.contact_id,
      touch_model: :first_touch, source: match[:source], confidence: match[:confidence],
      evidence: build_evidence(signals)
    )
  rescue ActiveRecord::RecordNotUnique
    GlintReach::Attribution.find_by(conversation_id: @conversation.id)
  end

  def build_evidence(signals)
    {
      'referer_host' => signals[:referer_host],
      'matched_token' => signals[:gr_tid],
      'matched_at' => Time.current.utc.iso8601
    }.merge(signals[:utms]).compact
  end
end
