# Handles one claimed schedule via GlintReach::Publishers::Runner.
# Idempotent: duplicate deliveries are no-ops. Transient provider errors trigger bounded retries
# via PublishPublicationJob so the same Publication record and attempt history are preserved.
class GlintReach::PublishScheduledJob < ApplicationJob
  queue_as :medium

  def perform(schedule_id)
    outcome = GlintReach::Publishers::Runner.run_schedule(schedule_id)
    return unless outcome&.dig(:retry_in)

    GlintReach::PublishPublicationJob.set(wait: outcome[:retry_in].seconds).perform_later(outcome[:publication_id])
  end

  def recover_stale(schedule_id, max_attempts:)
    schedule = GlintReach::Schedule.find_by(id: schedule_id)
    return if schedule.nil?

    ActiveRecord::Base.transaction do
      variant = GlintReach::ContentVariant.lock.find(schedule.content_variant_id)
      locked = GlintReach::Schedule.lock.find(schedule.id)
      next unless stale_recoverable?(locked)

      apply_stale_recovery(variant, locked, max_attempts)
    end
  end

  private

  def stale_recoverable?(schedule)
    return false unless schedule.dispatching? && schedule.dispatch_started_at < GlintReach::DispatchDueSchedulesJob::STALE_AFTER.ago

    !(schedule.publication&.ambiguous? || schedule.publication&.published?)
  end

  def apply_stale_recovery(variant, schedule, max_attempts)
    Rails.logger.warn("[GlintReach] stale_schedule schedule=#{schedule.id} attempts=#{schedule.attempts}/#{max_attempts}")
    if schedule.attempts < max_attempts
      schedule.update!(status: :pending, dispatch_started_at: nil)
      variant.update!(status: :scheduled) if variant.publishing?
    else
      schedule.mark_failed!(code: 'dispatch_timeout', message: I18n.t('errors.glint_reach.dispatch.dispatch_timeout'))
      variant.update!(status: :failed) if variant.publishing? || variant.scheduled?
    end
  end
end
