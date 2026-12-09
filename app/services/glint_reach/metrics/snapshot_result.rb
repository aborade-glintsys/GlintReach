# Normalized provider metrics response. `metrics` contains only confirmed keys; missing keys stay absent.
GlintReach::Metrics::SnapshotResult = Data.define(:availability, :metrics, :source_note)
