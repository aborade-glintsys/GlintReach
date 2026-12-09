# Shareable tracked link for a GlintReach campaign (and optional variant/publication).
# Visiting /glint_reach/l/:token increments click_count and redirects to destination_url with
# gr_tid=<token> plus UTM parameters appended, enabling reliable high-confidence attribution.
class GlintReach::TrackingLink < ApplicationRecord
  TOKEN_BYTES = 9

  belongs_to :account
  belongs_to :campaign, class_name: 'GlintReach::Campaign'
  belongs_to :content_variant, class_name: 'GlintReach::ContentVariant', optional: true
  belongs_to :publication, class_name: 'GlintReach::Publication', optional: true
  belongs_to :created_by, class_name: 'User'

  validates :token, presence: true, uniqueness: true
  validates :destination_url, presence: true, length: { maximum: 2_048 }
  validates :utm_source, :utm_medium, :utm_campaign, :utm_content, length: { maximum: 255 }
  validate :destination_url_safe
  validate :targets_belong_to_campaign

  before_validation :derive_defaults

  scope :recent, -> { order(id: :desc) }

  def short_url
    origin = ENV.fetch('FRONTEND_URL', 'http://localhost:3000').to_s.strip.chomp('/')
    "#{origin}/glint_reach/l/#{token}"
  end

  def redirect_url
    uri = URI.parse(destination_url)
    params = URI.decode_www_form(uri.query.to_s)
    append_params(params).each do |key, value|
      params << [key, value] unless params.any? { |k, _| k == key }
    end
    uri.query = URI.encode_www_form(params)
    uri.to_s
  end

  private

  def derive_defaults
    self.account_id ||= campaign&.account_id
    self.token ||= SecureRandom.urlsafe_base64(TOKEN_BYTES)
    self.destination_url = destination_url.to_s.strip
    %i[utm_source utm_medium utm_campaign utm_content].each do |attr|
      self[attr] = self[attr].to_s.strip.presence
    end
  end

  def append_params(existing)
    _ = existing
    {
      'gr_tid' => token,
      'utm_source' => utm_source,
      'utm_medium' => utm_medium,
      'utm_campaign' => utm_campaign,
      'utm_content' => utm_content
    }.compact_blank
  end

  def destination_url_safe
    return if destination_url.blank?

    uri = URI.parse(destination_url)
    valid = (uri.is_a?(URI::HTTP) || uri.is_a?(URI::HTTPS)) && uri.host.present? && uri.userinfo.blank?
    errors.add(:destination_url, :invalid) unless valid
  rescue URI::InvalidURIError
    errors.add(:destination_url, :invalid)
  end

  def targets_belong_to_campaign
    return unless campaign

    errors.add(:content_variant, :invalid) if content_variant && content_variant.content_item.campaign_id != campaign_id
    errors.add(:publication, :invalid) if publication && publication.campaign_id != campaign_id
  end
end
