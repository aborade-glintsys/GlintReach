# A connected external social account owned by a Chatwoot account.
# OAuth tokens are encrypted at rest with Active Record Encryption; storing any token is refused
# when encryption keys are not configured. Tokens are never serialized, logged or audited.
# == Schema Information
#
# Table name: glint_reach_social_accounts
#
#  id                         :bigint           not null, primary key
#  access_token               :text
#  avatar_url                 :string
#  conversation_sync_enabled  :boolean          default(FALSE), not null
#  display_name               :string           not null
#  granted_scopes             :string           default([]), not null, is an Array
#  last_error_code            :string
#  last_error_message         :string(500)
#  last_interaction_synced_at :datetime
#  last_verified_at           :datetime
#  profile_url                :string
#  provider                   :string           not null
#  provider_account_type      :string           default("member"), not null
#  refresh_expires_at         :datetime
#  refresh_token              :text
#  status                     :integer          default("connected"), not null
#  token_expires_at           :datetime
#  created_at                 :datetime         not null
#  updated_at                 :datetime         not null
#  account_id                 :bigint           not null
#  connected_by_id            :bigint           not null
#  inbox_id                   :bigint
#  provider_account_id        :string           not null
#
# Indexes
#
#  idx_on_status_token_expires_at_d75b05819e                   (status,token_expires_at)
#  index_glint_reach_social_accounts_on_account_id_and_status  (account_id,status)
#  index_glint_reach_social_accounts_on_inbox_id               (inbox_id)
#  index_glint_reach_social_accounts_unique_identity           (account_id,provider,provider_account_id) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (account_id => accounts.id) ON DELETE => cascade
#  fk_rails_...  (inbox_id => inboxes.id) ON DELETE => nullify
#
class GlintReach::SocialAccount < ApplicationRecord
  if ENV['ACTIVE_RECORD_ENCRYPTION_PRIMARY_KEY'].present?
    encrypts :access_token
    encrypts :refresh_token
  end

  belongs_to :account
  belongs_to :connected_by, class_name: 'User'
  belongs_to :inbox, optional: true

  enum :status, { connected: 0, expired: 1, revoked: 2, missing_scopes: 3, error: 4 }, validate: true

  validates :provider, presence: true, inclusion: { in: ->(_) { GlintReach::Social::Providers.keys } }
  validates :provider_account_id, presence: true, uniqueness: { scope: [:account_id, :provider] }
  validates :provider_account_type, presence: true
  validates :display_name, presence: true, length: { maximum: 255 }
  validates :last_error_message, length: { maximum: 500 }
  validate :encryption_must_be_configured, if: -> { access_token.present? || refresh_token.present? }
  validate :inbox_belongs_to_same_account, if: -> { inbox_id.present? }

  scope :active_connection, -> { where(status: :connected) }
  scope :recent, -> { order(updated_at: :desc, id: :desc) }

  def provider_client
    GlintReach::Social::Providers.build(provider)
  end

  def capabilities
    provider_client.capabilities(account_type: provider_account_type)
  end

  def ingestion_adapter
    GlintReach::Ingestion::Providers.build(provider)
  end

  def missing_ingestion_scopes
    ingestion_adapter.required_read_scopes - Array(granted_scopes)
  end

  def missing_reply_scopes
    ingestion_adapter.required_reply_scopes - Array(granted_scopes)
  end

  def ingestion_ready?
    connected? && !token_expired? && conversation_sync_enabled? && inbox_id.present? &&
      ingestion_adapter.supported? && missing_ingestion_scopes.empty?
  end

  def reply_ready?
    connected? && !token_expired? && conversation_sync_enabled? &&
      ingestion_adapter.reply_supported? && missing_reply_scopes.empty?
  end

  def token_expired?(at: Time.current)
    token_expires_at.present? && token_expires_at <= at
  end

  def clear_tokens!
    update!(access_token: nil, refresh_token: nil, token_expires_at: nil, refresh_expires_at: nil)
  end

  def mark_status!(new_status, code: nil, message: nil)
    update!(status: new_status, last_error_code: code, last_error_message: message&.to_s&.truncate(500),
            last_verified_at: Time.current)
  end

  private

  def encryption_must_be_configured
    return if Chatwoot.encryption_configured?

    errors.add(:base, I18n.t('errors.glint_reach.social.encryption_required'))
  end

  def inbox_belongs_to_same_account
    return if inbox&.account_id == account_id

    errors.add(:inbox_id, :invalid)
  end
end

GlintReach::SocialAccount.include_mod_with('Audit::GlintReach::SocialAccount')
