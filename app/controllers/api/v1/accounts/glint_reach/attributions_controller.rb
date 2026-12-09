# Lists campaign-attributed conversations for Current.account with optional filters.
class Api::V1::Accounts::GlintReach::AttributionsController < Api::V1::Accounts::GlintReach::BaseController
  RESULTS_PER_PAGE = 25

  def index
    @current_page = [params[:page].to_i, 1].max
    scope = filtered_scope
    @count = scope.count
    @attributions = scope.includes(:campaign, :content_variant, :tracking_link, conversation: :contact)
                         .recent.page(@current_page).per(RESULTS_PER_PAGE)
  end

  private

  def filtered_scope
    scope = Current.account.glint_reach_attributions
    scope = scope.where(campaign_id: params[:campaign_id]) if params[:campaign_id].present?
    scope = scope.where(source: params[:source]) if GlintReach::Attribution.sources.key?(params[:source].to_s)
    scope = scope.where(confidence: params[:confidence]) if GlintReach::Attribution.confidences.key?(params[:confidence].to_s)
    scope
  end
end
