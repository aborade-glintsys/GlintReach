# Account-scoped social account connections. Tokens are never rendered or accepted from the client.
class Api::V1::Accounts::GlintReach::SocialAccountsController < Api::V1::Accounts::GlintReach::BaseController
  def index
    @social_accounts = Current.account.glint_reach_social_accounts.includes(:connected_by, :inbox).recent
  end

  # Named start_oauth so it does not shadow Pundit::Authorization#authorize.
  def start_oauth
    result = GlintReach::Social::OauthFlow.start(
      account: Current.account,
      user: Current.user,
      provider_key: params.require(:provider)
    )
    cookies[GlintReach::Social::OauthFlow::COOKIE_NAME] = {
      value: result[:nonce],
      httponly: true,
      secure: request.ssl?,
      same_site: :lax,
      path: '/glint_reach/oauth',
      expires: GlintReach::OauthState::TTL.from_now
    }
    render json: { url: result[:url] }
  rescue GlintReach::Social::Error => e
    render json: { error: e.message, code: e.code }, status: :unprocessable_entity
  end

  def destroy
    @social_account = Current.account.glint_reach_social_accounts.find(params[:id])
    GlintReach::Social::OauthFlow.disconnect(social_account: @social_account)
    render :show
  end

  def conversation_sync
    @social_account = Current.account.glint_reach_social_accounts.find(params[:id])
    enabled = ActiveModel::Type::Boolean.new.cast(params[:enabled])
    if enabled
      GlintReach::Ingestion::InboxProvisioner.ensure_inbox!(
        social_account: @social_account, inbox_id: params[:inbox_id]
      )
    end
    @social_account.update!(conversation_sync_enabled: enabled)
    render :show
  end

  def sync_interactions
    @social_account = Current.account.glint_reach_social_accounts.find(params[:id])
    GlintReach::SyncInteractionsJob.perform_later(social_account_id: @social_account.id)
    render json: { queued: true }, status: :accepted
  end
end
