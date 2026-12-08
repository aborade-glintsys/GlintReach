# Account-scoped campaign analytics overview, campaign/content breakdowns, and CSV export.
class Api::V1::Accounts::GlintReach::AnalyticsController < Api::V1::Accounts::GlintReach::BaseController
  def show
    report = GlintReach::Analytics::Report.new(account: Current.account, params: report_params)
    render json: report.perform
  rescue GlintReach::Analytics::Report::InvalidRange => e
    render json: { error: e.message }, status: :unprocessable_entity
  end

  def export
    report = GlintReach::Analytics::Report.new(account: Current.account, params: report_params)
    csv = GlintReach::Analytics::CsvExporter.generate(report)
    filename = "glintreach-analytics-#{report.from_date}-to-#{report.to_date}.csv"
    send_data csv, filename: filename, type: 'text/csv; charset=utf-8', disposition: 'attachment'
  rescue GlintReach::Analytics::Report::InvalidRange => e
    render json: { error: e.message }, status: :unprocessable_entity
  end

  private

  def report_params
    params.permit(:from, :to, :timezone, :campaign_id, :social_account_id, :page)
  end
end
