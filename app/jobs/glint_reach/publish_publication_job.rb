# Executes a queued Publication (either a bounded retry of a transient error or a manual retry).
class GlintReach::PublishPublicationJob < ApplicationJob
  queue_as :medium

  def perform(publication_id)
    outcome = GlintReach::Publishers::Runner.run_publication(publication_id)
    return unless outcome&.dig(:retry_in)

    self.class.set(wait: outcome[:retry_in].seconds).perform_later(outcome[:publication_id])
  end
end
