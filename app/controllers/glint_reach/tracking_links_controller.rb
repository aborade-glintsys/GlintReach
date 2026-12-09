# Public redirect for GlintReach tracked links (/glint_reach/l/:token).
# Increments click_count and redirects to the validated destination_url with gr_tid + UTMs appended.
class GlintReach::TrackingLinksController < ApplicationController
  def show
    link = GlintReach::TrackingLink.find_by(token: params[:token].to_s)
    return head(:not_found) unless link&.account&.feature_enabled?(:glint_reach)

    GlintReach::TrackingLink.where(id: link.id).update_all('click_count = click_count + 1') # rubocop:disable Rails/SkipsModelValidations
    redirect_to link.redirect_url, allow_other_host: true
  end
end
