# Read-only campaign attribution context for a Chatwoot conversation.
# Accessible to any account member (agent or administrator) authorized to view that conversation
# when glint_reach is enabled. Never exposes another account's campaign data.
class Api::V1::Accounts::GlintReach::ConversationAttributionsController < Api::V1::Accounts::BaseController
  before_action :ensure_glint_reach_enabled

  def show
    @conversation = Current.account.conversations.find_by!(display_id: params[:display_id])
    authorize @conversation, :show?
    @attribution = Current.account.glint_reach_attributions
                          .includes(:campaign, :content_variant, :tracking_link)
                          .find_by(conversation_id: @conversation.id)
    @can_open_campaign = Current.account_user&.administrator? || false
  end

  private

  def ensure_glint_reach_enabled
    return if Current.account.feature_enabled?(:glint_reach)

    render json: { error: I18n.t('errors.glint_reach.not_enabled') }, status: :forbidden
  end
end
