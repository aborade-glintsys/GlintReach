# Admin management of tracked landing-page links for a campaign.
class Api::V1::Accounts::GlintReach::TrackingLinksController < Api::V1::Accounts::GlintReach::BaseController
  before_action :fetch_campaign
  before_action :ensure_campaign_editable, only: [:create, :destroy]

  def index
    @tracking_links = @campaign.tracking_links.recent
  end

  def create
    @tracking_link = @campaign.tracking_links.create!(link_params.merge(created_by: Current.user))
    render :show
  end

  def destroy
    @campaign.tracking_links.find(params[:id]).destroy!
    head :ok
  end

  private

  def fetch_campaign
    @campaign = campaigns.find(params[:campaign_id])
  end

  def link_params
    params.require(:tracking_link).permit(
      :destination_url, :content_variant_id, :publication_id, :utm_source, :utm_medium, :utm_campaign, :utm_content
    )
  end
end
