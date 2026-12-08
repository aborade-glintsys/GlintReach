# Ensures a GlintReach::SocialAccount is bound to a standard Chatwoot Inbox in the same account.
# Reuses an explicit admin-selected inbox_id or provisions a dedicated Channel::Api inbox.
class GlintReach::Ingestion::InboxProvisioner
  def self.ensure_inbox!(social_account:, inbox_id: nil)
    new(social_account: social_account, inbox_id: inbox_id).ensure_inbox!
  end

  def initialize(social_account:, inbox_id: nil)
    @social_account = social_account
    @account = social_account.account
    @inbox_id = inbox_id
  end

  def ensure_inbox!
    return bind_existing_inbox! if @inbox_id.present?
    return @social_account.inbox if @social_account.inbox.present?

    provision_api_inbox!
  end

  private

  def bind_existing_inbox!
    inbox = @account.inboxes.find(@inbox_id)
    @social_account.update!(inbox: inbox)
    inbox
  end

  def provision_api_inbox!
    ActiveRecord::Base.transaction do
      channel = Channel::Api.create!(account: @account)
      inbox_name = "GlintReach · #{@social_account.provider.capitalize} (#{@social_account.display_name})".truncate(255)
      inbox = @account.inboxes.create!(name: inbox_name, channel: channel)
      @social_account.update!(inbox: inbox)
      inbox
    end
  end
end
