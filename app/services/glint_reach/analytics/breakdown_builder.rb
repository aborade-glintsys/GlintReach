# Builds paginated campaign-level and content/publication-level analytics rows using batched SQL.
class GlintReach::Analytics::BreakdownBuilder
  def initialize(report)
    @report = report
  end

  def campaigns(scope, paginate: true)
    total = scope.count
    records = scope.order(updated_at: :desc)
    records = records.page(@report.page).per(GlintReach::Analytics::Report::PER_PAGE) if paginate
    rows = build_campaign_rows(records)
    paginate ? { meta: { count: total, current_page: @report.page }, payload: rows } : rows
  end

  def publications(scope)
    total = scope.count
    records = scope.includes(:campaign, content_variant: :content_item)
                   .order(published_at: :desc).page(@report.page).per(GlintReach::Analytics::Report::PER_PAGE)
    snaps = @report.latest_snapshots_for(records.map(&:id)).index_by(&:publication_id)
    attrs = @report.scoped_attributions.where(publication_id: records.map(&:id)).group(:publication_id).count
    payload = records.map { |pub| format_publication(pub, snaps[pub.id], attrs[pub.id].to_i) }
    { meta: { count: total, current_page: @report.page }, payload: payload }
  end

  private

  def build_campaign_rows(campaigns)
    ids = campaigns.map(&:id)
    return [] if ids.empty?

    counts = campaign_counts(ids)
    snaps = campaign_snapshots(ids)
    campaigns.map { |campaign| format_campaign(campaign, counts, snaps[campaign.id] || []) }
  end

  def campaign_counts(ids)
    {
      clicks: GlintReach::TrackingLink.where(account_id: @report.account.id, campaign_id: ids).group(:campaign_id).sum(:click_count),
      attributions: @report.scoped_attributions.where(campaign_id: ids).group(:campaign_id).count,
      outcomes: @report.scoped_outcomes.where(campaign_id: ids).group(:campaign_id).count
    }
  end

  def campaign_snapshots(ids)
    pub_ids = GlintReach::Publication.where(account_id: @report.account.id, campaign_id: ids).published.pluck(:id)
    @report.latest_snapshots_for(pub_ids).group_by(&:campaign_id)
  end

  def format_campaign(campaign, counts, snapshots)
    provider_metrics = @report.aggregate_provider_metrics(snapshots)
    {
      id: campaign.id, name: campaign.name, status: campaign.status, objective: campaign.objective,
      tracked_link_clicks: counts[:clicks][campaign.id].to_i,
      attributed_conversations: counts[:attributions][campaign.id].to_i,
      outcomes_count: counts[:outcomes][campaign.id].to_i,
      **provider_metrics.symbolize_keys
    }
  end

  def format_publication(pub, snap, attributed_count)
    metrics = @report.aggregate_provider_metrics(snap ? [snap] : [])
    {
      id: pub.id, campaign_id: pub.campaign_id, campaign_name: pub.campaign.name,
      title: pub.content_variant.content_item.title, platform: pub.provider,
      external_post_id: pub.external_post_id, external_post_url: pub.external_post_url,
      published_at: pub.published_at&.to_i, attributed_conversations: attributed_count,
      **metrics.symbolize_keys
    }
  end
end
