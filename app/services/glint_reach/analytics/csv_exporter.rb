require 'csv'

# Exports scoped campaign analytics to UTF-8 CSV with spreadsheet formula-injection protection.
# Missing provider metrics are written as "Unavailable", never as 0.
class GlintReach::Analytics::CsvExporter
  FORMULA_PREFIXES = /\A[\t\r=+\-@]/
  HEADERS = [
    'Campaign ID', 'Campaign Name', 'Status', 'Objective',
    'Tracked Link Clicks', 'Attributed Conversations', 'Business Outcomes',
    'Provider Metrics Status', 'Impressions', 'Reach', 'Reactions', 'Comments', 'Shares', 'Provider Clicks'
  ].freeze

  def self.generate(report)
    new(report).generate
  end

  def initialize(report)
    @report = report
  end

  def generate
    body = CSV.generate(headers: true) do |csv|
      csv << HEADERS
      @report.each_campaign_export_batch do |rows|
        rows.each { |row| csv << format_row(row) }
      end
    end
    "\uFEFF#{body}"
  end

  private

  def format_row(row)
    [
      row[:id], safe_cell(row[:name]), row[:status], row[:objective],
      row[:tracked_link_clicks], row[:attributed_conversations], row[:outcomes_count],
      row[:provider_metrics_status],
      metric_cell(row[:impressions]), metric_cell(row[:reach]), metric_cell(row[:reactions]),
      metric_cell(row[:comments]), metric_cell(row[:shares]), metric_cell(row[:clicks])
    ]
  end

  def metric_cell(value)
    value.nil? ? 'Unavailable' : value
  end

  def safe_cell(value)
    str = value.to_s
    str.match?(FORMULA_PREFIXES) ? "'#{str}" : str
  end
end
