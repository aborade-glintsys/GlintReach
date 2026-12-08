# GlintReach Campaign Analytics & Metric Dictionary (Phase 10)

All values in GlintReach Analytics come from persisted, verified database records. Missing provider metrics and undefined averages/rates return `null` and render as **Unavailable** — never as a fake `0`. ROI and Cost Per Acquisition (CPA) are **not calculated** because ad spend and revenue data are not tracked.

## 1. Metric dictionary

### Group A — Social performance
| Metric | Meaning | Source | Window & Timezone | Refresh cadence | Known limitations |
| --- | --- | --- | --- | --- | --- |
| `tracked_link_clicks` | Total redirects through campaign tracked links (`/glint_reach/l/:token`) | `glint_reach_tracking_links.click_count` | Cumulative per scoped campaign/publication | Real-time on redirect | Includes repeat clicks and automated link previews |
| `published_posts` | Confirmed published posts with an external provider post ID | `glint_reach_publications` (`status = published`) | `published_at` inside `[from, to]` in selected IANA timezone | Real-time on publish | Excludes failed/ambiguous attempts |
| `impressions`, `reach`, `reactions`, `comments`, `shares`, `clicks` | Provider-reported post metrics | Latest `glint_reach_metric_snapshots` per publication in `bucket_date: from..to` | UTC daily bucket (`bucket_date`) | Daily via `GlintReach::SyncMetricsJob` (04:00 UTC) | **LinkedIn self-serve (`w_member_social`) does not expose post analytics** (`r_member_postAnalytics` requires restricted approval). Shown as **Unavailable** until approved |

### Group B — Chatwoot engagement
| Metric | Meaning | Source | Window & Timezone | Refresh cadence | Known limitations |
| --- | --- | --- | --- | --- | --- |
| `attributed_conversations` | Chatwoot conversations attributed to scoped campaigns (first-touch) | `glint_reach_attributions` | `created_at` inside `[from, to]` in selected IANA timezone | Real-time on attribution | Only counts conversations with explicit observable signals (`gr_tid`, `gr_campaign`, unambiguous `utm_campaign`, or verified webhook) |
| `inbound_enquiries` | Incoming messages on attributed conversations | `messages` (`message_type = incoming`) | `created_at` inside `[from, to]` in selected IANA timezone | Real-time | Counts messages on attributed conversations |
| `avg_first_response_seconds` | Mean time to first agent response on attributed conversations | `reporting_events` (`name = first_response`) | Across attributed conversations in window | Real-time (Chatwoot `ReportingEventListener`) | Shown as **Unavailable** when no attributed conversation has a first response yet |
| `resolved_conversations` / `resolution_rate` | Attributed conversations currently resolved, and `resolved / attributed` | `conversations` (`status = resolved`) | Attributed conversations in window | Real-time | `resolution_rate` is **Unavailable** when `attributed_conversations = 0` |

### Group C — Business outcomes
| Metric | Meaning | Source | Window & Timezone | Refresh cadence | Known limitations |
| --- | --- | --- | --- | --- | --- |
| `qualified_lead`, `demo_booked`, `conversion`, `total` | Explicitly recorded business outcomes linked to a campaign (and optionally an attributed conversation) | `glint_reach_outcomes` | `occurred_at` inside `[from, to]` in selected IANA timezone | Real-time on explicit API/UI record | Never estimated or inferred automatically |

## 2. CSV export safety
- `GET /api/v1/accounts/:id/glint_reach/analytics/export` returns UTF-8 CSV (with BOM for Excel compatibility) scoped strictly to `Current.account` and the active filters.
- Cells starting with `=`, `+`, `-`, `@`, `\t`, or `\r` are prefixed with `'` to neutralize spreadsheet formula injection.
- Missing provider metrics are exported as `Unavailable`, never `0`.
