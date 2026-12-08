# Account-scoped campaign analytics report across three separated metric groups:
#   1) Social performance (tracked link clicks + confirmed provider snapshots; nil when unavailable)
#   2) Chatwoot engagement (attributed conversations, inbound enquiries, first response, resolution)
#   3) Business outcomes (explicitly recorded qualified leads, booked demos, conversions)
# ROI and CPA are intentionally omitted because ad spend is not tracked.
class GlintReach::Analytics::Report
  class InvalidRange < StandardError; end

  MAX_DAYS = 366
  DEFAULT_DAYS = 30
  PER_PAGE = 25
  METRIC_KEYS = GlintReach::MetricSnapshot::METRIC_KEYS

  attr_reader :account, :from_date, :to_date, :timezone, :time_range, :campaign_id, :social_account_id, :page

  def initialize(account:, params: {})
    @account = account
    @timezone = resolve_timezone(params[:timezone])
    @zone = ActiveSupport::TimeZone[@timezone]
    @from_date, @to_date = resolve_dates(params[:from], params[:to])
    @time_range = @zone.parse(@from_date.iso8601).beginning_of_day..@zone.parse(@to_date.iso8601).end_of_day
    @campaign_id = params[:campaign_id].presence&.to_i
    @social_account_id = params[:social_account_id].presence&.to_i
    @page = [params[:page].to_i, 1].max
  end

  def perform
    builder = GlintReach::Analytics::BreakdownBuilder.new(self)
    {
      meta: report_meta, social: social_summary, engagement: engagement_summary, outcomes: outcomes_summary,
      campaigns: builder.campaigns(scoped_campaigns),
      publications: builder.publications(scoped_publications.where(published_at: time_range))
    }
  end

  def each_campaign_export_batch
    builder = GlintReach::Analytics::BreakdownBuilder.new(self)
    scoped_campaigns.in_batches(of: 200) do |batch|
      yield(builder.rows_for_batch(batch.order(updated_at: :desc).to_a))
    end
  end

  def scoped_attributions
    scope = account.glint_reach_attributions.where(created_at: time_range)
    scope = scope.where(campaign_id: campaign_id) if campaign_id
    return scope unless social_account_id

    scope.where(publication_id: scoped_publications.select(:id))
  end

  def scoped_outcomes
    scope = account.glint_reach_outcomes.where(occurred_at: time_range)
    campaign_id ? scope.where(campaign_id: campaign_id) : scope
  end

  def latest_snapshots_for(publication_ids_or_scope)
    return [] if publication_ids_or_scope.is_a?(Array) && publication_ids_or_scope.empty?

    GlintReach::MetricSnapshot.where(account_id: account.id, publication_id: publication_ids_or_scope, bucket_date: from_date..to_date)
                              .select('DISTINCT ON (publication_id) glint_reach_metric_snapshots.*')
                              .order(:publication_id, bucket_date: :desc, captured_at: :desc)
                              .to_a
  end

  def aggregate_provider_metrics(snapshots)
    totals = METRIC_KEYS.index_with do |key|
      values = snapshots.filter_map { |snap| snap.metrics[key] }
      values.empty? ? nil : values.sum(&:to_i)
    end
    present = totals.values.compact.size
    status = if present == METRIC_KEYS.size
               'available'
             else
               (present.positive? ? 'partial' : 'unavailable')
             end
    totals.merge('provider_metrics_status' => status)
  end

  private

  def resolve_timezone(raw)
    name = raw.presence || default_account_timezone
    TZInfo::Timezone.get(name)
    name
  rescue TZInfo::InvalidTimezoneIdentifier
    raise InvalidRange, I18n.t('errors.glint_reach.analytics.invalid_range')
  end

  def default_account_timezone
    tz = account.reporting_timezone.presence
    (tz && ActiveSupport::TimeZone[tz]&.tzinfo&.name) || 'UTC'
  end

  def resolve_dates(raw_from, raw_to)
    today = @zone.now.to_date
    to = raw_to.present? ? Date.iso8601(raw_to.to_s) : today
    from = raw_from.present? ? Date.iso8601(raw_from.to_s) : (to - (DEFAULT_DAYS - 1))
    raise InvalidRange, I18n.t('errors.glint_reach.analytics.invalid_range') if to < from || (to - from).to_i >= MAX_DAYS

    [from, to]
  rescue Date::Error
    raise InvalidRange, I18n.t('errors.glint_reach.analytics.invalid_range')
  end

  def report_meta
    {
      from: from_date.iso8601, to: to_date.iso8601, timezone: timezone,
      attribution_model: 'first_touch', roi_available: false,
      note: 'Missing provider metrics are shown as unavailable, never zero. ROI/CPA are omitted because spend is not tracked.'
    }
  end

  def scoped_campaigns
    scope = account.glint_reach_campaigns
    scope = scope.where(id: campaign_id) if campaign_id
    return scope unless social_account_id

    scope.where(id: GlintReach::Publication.where(account_id: account.id, social_account_id: social_account_id).select(:campaign_id))
  end

  def scoped_publications
    scope = GlintReach::Publication.where(account_id: account.id).published
    scope = scope.where(campaign_id: campaign_id) if campaign_id
    social_account_id ? scope.where(social_account_id: social_account_id) : scope
  end

  def social_summary
    pubs = scoped_publications
    snapshots = latest_snapshots_for(pubs.select(:id))
    aggregate_provider_metrics(snapshots).merge(
      'tracked_link_clicks' => tracked_link_clicks(pubs),
      'published_posts' => pubs.where(published_at: time_range).count
    )
  end

  def tracked_link_clicks(pubs)
    scope = GlintReach::TrackingLink.where(account_id: account.id)
    scope = scope.where(campaign_id: campaign_id) if campaign_id
    scope = scope.where(publication_id: pubs.select(:id)) if social_account_id
    scope.sum(:click_count)
  end

  def engagement_summary
    attrs = scoped_attributions
    total = attrs.count
    conv_scope = attrs.select(:conversation_id)
    resolved = total.zero? ? 0 : Conversation.where(account_id: account.id, id: conv_scope, status: :resolved).count
    {
      attributed_conversations: total, inbound_enquiries: count_inbound(conv_scope, total),
      avg_first_response_seconds: avg_first_response(conv_scope, total),
      resolved_conversations: resolved, resolution_rate: total.positive? ? (resolved.to_f / total).round(4) : nil,
      by_source: attrs.group(:source).count, by_confidence: attrs.group(:confidence).count
    }
  end

  def count_inbound(conv_scope, total)
    return 0 if total.zero?

    Message.where(account_id: account.id, conversation_id: conv_scope, message_type: :incoming, created_at: time_range).count
  end

  def avg_first_response(conv_scope, total)
    return nil if total.zero?

    ReportingEvent.where(account_id: account.id, conversation_id: conv_scope, name: 'first_response').average(:value)&.to_f&.round(1)
  end

  def outcomes_summary
    counts = scoped_outcomes.group(:kind).count
    {
      total: counts.values.sum, qualified_lead: counts['qualified_lead'].to_i,
      demo_booked: counts['demo_booked'].to_i, conversion: counts['conversion'].to_i
    }
  end
end
