# Explicit business outcomes (qualified_lead, demo_booked, conversion) for a campaign.
class Api::V1::Accounts::GlintReach::OutcomesController < Api::V1::Accounts::GlintReach::BaseController
  before_action :fetch_campaign

  def index
    @outcomes = @campaign.outcomes.includes(:recorded_by, :conversation).recent.limit(100)
  end

  def create
    @outcome = @campaign.outcomes.create!(outcome_params.merge(recorded_by: Current.user, conversation: find_conversation))
    render :show
  end

  private

  def fetch_campaign
    @campaign = campaigns.find(params[:campaign_id])
  end

  def find_conversation
    display_id = params.dig(:outcome, :conversation_display_id).presence
    return nil unless display_id

    Current.account.conversations.find_by!(display_id: display_id)
  end

  def outcome_params
    params.require(:outcome).permit(:kind, :notes, :occurred_at, :external_event_id)
  end
end
