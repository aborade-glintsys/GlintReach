# Executes one publication (scheduled or manual retry) with strict revalidation, no DB locks held
# across outbound HTTP, bounded retries for transient errors, and ambiguous-outcome protection.
class GlintReach::Publishers::Runner
  MAX_ATTEMPTS = 3

  def self.run_schedule(schedule_id, publisher: nil) = new(publisher: publisher).run_schedule(schedule_id)
  def self.run_publication(publication_id, publisher: nil) = new(publisher: publisher).run_publication(publication_id)

  def initialize(publisher: nil)
    @injected_publisher = publisher
  end

  def run_schedule(schedule_id)
    schedule = GlintReach::Schedule.find_by(id: schedule_id)
    return nil if schedule.nil?

    claimed = claim_for_schedule(schedule)
    execute(claimed) if claimed
  end

  def run_publication(publication_id)
    publication = GlintReach::Publication.find_by(id: publication_id)
    return nil if publication.nil?

    claimed = claim_for_publication(publication)
    execute(claimed) if claimed
  end

  private

  def claim_for_schedule(schedule)
    with_locks(variant_id: schedule.content_variant_id, schedule_id: schedule.id) do |variant, locked_schedule, _|
      next nil unless schedule_claimable?(variant, locked_schedule)

      publication = locked_schedule.publication || build_publication(variant: variant, schedule: locked_schedule)
      prepare_claim(variant: variant, schedule: locked_schedule, publication: publication,
                    approval_id: locked_schedule.approval_id, social_account_id: locked_schedule.social_account_id)
    end
  end

  def schedule_claimable?(variant, schedule)
    return false unless schedule.dispatching?

    existing = schedule.publication
    return existing.queued? && variant.publishing? if existing

    variant.scheduled?
  end

  def claim_for_publication(publication)
    with_locks(variant_id: publication.content_variant_id, schedule_id: publication.schedule_id,
               publication_id: publication.id) do |variant, locked_schedule, locked_pub|
      next nil unless locked_pub.queued? && (variant.publishing? || variant.failed?)

      prepare_claim(variant: variant, schedule: locked_schedule, publication: locked_pub,
                    approval_id: locked_pub.approval_id, social_account_id: locked_pub.social_account_id)
    end
  end

  def prepare_claim(variant:, schedule:, publication:, approval_id:, social_account_id:)
    started_at = Time.current
    code = preflight_ineligibility(variant: variant, approval_id: approval_id)
    return fail_before_http(variant, schedule, publication, code: code, started_at: started_at) if code

    publisher = @injected_publisher || GlintReach::Publishers.build(variant.platform)
    return fail_before_http(variant, schedule, publication, code: 'publisher_unavailable', started_at: started_at) if publisher.nil?

    social_account = resolve_social_account(variant, social_account_id)
    return fail_before_http(variant, schedule, publication, code: 'social_account_missing', started_at: started_at) if social_account.nil?

    publisher.validate(variant: variant, social_account: social_account)
    mark_publishing!(variant, publication, social_account, started_at)
    { variant_id: variant.id, schedule_id: schedule&.id, publication_id: publication.id,
      social_account_id: social_account.id, publisher: publisher, started_at: started_at }
  rescue GlintReach::Publishers::Error => e
    fail_before_http(variant, schedule, publication, code: e.code, started_at: started_at, custom_message: e.message)
  end

  def mark_publishing!(variant, publication, social_account, started_at)
    publication.update!(
      status: :publishing, social_account: social_account, attempts: publication.attempts + 1,
      last_attempt_at: started_at, error_code: nil, error_message: nil
    )
    variant.update!(status: :publishing) unless variant.publishing?
  end

  def execute(claimed)
    variant = GlintReach::ContentVariant.includes(assets: { file_attachment: :blob }).find(claimed[:variant_id])
    social_account = GlintReach::SocialAccount.find(claimed[:social_account_id])
    publication = GlintReach::Publication.find(claimed[:publication_id])
    result = claimed[:publisher].publish(variant: variant, social_account: social_account, publication: publication)
    record_success(claimed, result)
  rescue GlintReach::Publishers::Error => e
    record_error(claimed, e)
  rescue StandardError => e
    ChatwootExceptionTracker.new(e, account: variant&.account).capture_exception
    record_error(claimed, GlintReach::Publishers::Error::AmbiguousOutcome.new('Unexpected error during publishing'))
  end

  def record_success(claimed, result)
    with_locks(variant_id: claimed[:variant_id], schedule_id: claimed[:schedule_id],
               publication_id: claimed[:publication_id]) do |variant, schedule, publication|
      publication.record_attempt!(started_at: claimed[:started_at], outcome: 'published',
                                  http_status: result.metadata['http_status'])
      publication.update!(
        status: :published, external_post_id: result.external_post_id, external_post_url: result.external_post_url,
        provider_metadata: result.metadata, published_at: Time.current, error_code: nil, error_message: nil
      )
      schedule&.update!(status: :dispatched, finished_at: Time.current, error_code: nil, error_message: nil)
      variant.update!(status: :published)
    end
    nil
  end

  def record_error(claimed, error)
    handle_auth_revocation(claimed[:social_account_id], error)
    with_locks(variant_id: claimed[:variant_id], schedule_id: claimed[:schedule_id],
               publication_id: claimed[:publication_id]) do |variant, schedule, publication|
      message = error_copy(error)
      if error.retryable? && publication.attempts < MAX_ATTEMPTS
        schedule_retry(publication, claimed, error, message)
      else
        finalize_failure(variant, schedule, publication, claimed, error: error, message: message)
      end
    end
  end

  def schedule_retry(publication, claimed, error, message)
    log_publish_event('publish_retry', publication, error)
    publication.record_attempt!(started_at: claimed[:started_at], outcome: 'retry_scheduled',
                                error_code: error.code, error_message: message, http_status: error.http_status)
    publication.update!(status: :queued, error_code: error.code, error_message: message)
    { retry_in: error.retry_after || ((2**publication.attempts) * 15), publication_id: publication.id }
  end

  def finalize_failure(variant, schedule, publication, claimed, **failure)
    error = failure[:error]
    message = failure[:message]
    pub_status = error.ambiguous? ? :ambiguous : :failed
    log_publish_event("publish_#{pub_status}", publication, error)
    publication.record_attempt!(started_at: claimed[:started_at], outcome: pub_status.to_s,
                                error_code: error.code, error_message: message, http_status: error.http_status)
    publication.update!(status: pub_status, error_code: error.code, error_message: message)
    schedule&.mark_failed!(code: error.code, message: message)
    variant.update!(status: :failed) if variant.publishing? || variant.scheduled?
    nil
  end

  def log_publish_event(event, publication, error)
    msg = "[GlintReach] #{event} pub=#{publication.id} provider=#{publication.provider} att=#{publication.attempts} code=#{error.code}"
    Rails.logger.warn("#{msg} status=#{error.http_status}")
  end

  def fail_before_http(variant, schedule, publication, **failure)
    code = failure[:code]
    started_at = failure[:started_at]
    default_msg = I18n.t("errors.glint_reach.dispatch.#{code}", default: I18n.t('errors.glint_reach.dispatch.unexpected'))
    message = failure[:custom_message].presence || default_msg
    publication.attempts += 1
    publication.record_attempt!(started_at: started_at, outcome: 'failed', error_code: code, error_message: message)
    publication.update!(status: :failed, error_code: code, error_message: message, last_attempt_at: started_at)
    schedule&.mark_failed!(code: code, message: message)
    variant.update!(status: :failed) if variant.publishing? || variant.scheduled?
    nil
  end

  def handle_auth_revocation(social_account_id, error)
    return unless error.is_a?(GlintReach::Publishers::Error::AuthExpired) && error.http_status == 401

    GlintReach::SocialAccount.find_by(id: social_account_id)&.update!(
      access_token: nil, refresh_token: nil, status: :revoked, last_error_code: 'revoked',
      last_error_message: I18n.t('errors.glint_reach.social.revoked'), last_verified_at: Time.current
    )
  end

  def preflight_ineligibility(variant:, approval_id:)
    return 'glint_reach_disabled' unless variant.account.feature_enabled?(:glint_reach)
    return 'campaign_not_active' unless variant.content_item.campaign.active?
    return 'approval_invalid' unless approval_valid?(variant, approval_id)

    nil
  end

  def approval_valid?(variant, approval_id)
    latest = variant.approvals.last
    latest&.approved? && latest.id == approval_id && latest.content_digest == variant.content_digest
  end

  def resolve_social_account(variant, social_account_id)
    scope = variant.account.glint_reach_social_accounts.where(provider: variant.platform)
    return scope.find_by(id: social_account_id) if social_account_id.present?

    connected = scope.active_connection.order(:id).to_a
    connected.size == 1 ? connected.first : nil
  end

  def build_publication(variant:, schedule:)
    variant.publications.create!(schedule: schedule, approval_id: schedule.approval_id,
                                 social_account_id: schedule.social_account_id, requested_by_id: schedule.scheduled_by_id)
  end

  def error_copy(error)
    return error.message if error.is_a?(GlintReach::Publishers::Error::ValidationError) && error.message.present?

    I18n.t("errors.glint_reach.dispatch.#{error.code}", default: I18n.t('errors.glint_reach.dispatch.unexpected'))
  end

  def with_locks(variant_id:, schedule_id: nil, publication_id: nil)
    ActiveRecord::Base.transaction do
      variant = GlintReach::ContentVariant.lock.find(variant_id)
      schedule = schedule_id ? GlintReach::Schedule.lock.find(schedule_id) : nil
      publication = publication_id ? GlintReach::Publication.lock.find(publication_id) : nil
      yield variant, schedule, publication
    end
  end
end
