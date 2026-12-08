require 'rails_helper'

RSpec.describe GlintReach::Analytics::CsvExporter do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }

  it 'exports campaign metrics with Unavailable for missing provider metrics and neutralizes formulas' do
    create(:glint_reach_campaign, account: account, created_by: admin, name: '=HYPERLINK("http://evil")')
    report = GlintReach::Analytics::Report.new(account: account, params: { from: '2026-05-01', to: '2026-05-31', timezone: 'UTC' })

    csv = described_class.generate(report)
    expect(csv).to start_with("\uFEFF")
    parsed = CSV.parse(csv.delete_prefix("\uFEFF"), headers: true)
    expect(parsed.first['Campaign Name']).to eq("'=HYPERLINK(\"http://evil\")")
    expect(parsed.first['Impressions']).to eq('Unavailable')
    expect(parsed.first['Tracked Link Clicks']).to eq('0')
  end
end
