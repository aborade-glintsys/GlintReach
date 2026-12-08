# GlintReach Conversation Integration & Campaign Attribution (Phase 09)

Connects campaign-driven enquiries directly to Chatwoot's existing `Conversation`, `Contact`, and `Inbox` records without creating a parallel CRM or relying on labels as the source of truth.

## 1. Attribution model & rules
- **Model:** **First-touch per conversation** (`touch_model: first_touch`). One primary `GlintReach::Attribution` record per `conversation_id` (enforced by a unique index), immutable once recorded so later interactions do not overwrite the originating campaign.
- **Strict precedence (`GlintReach::Attribution::Resolver`), scoped to `conversation.account_id`:**
  1. `gr_tid` (tracked link token in `additional_attributes['referer']` or `custom_attributes['gr_tid']`) → `source: tracked_link`, `confidence: high`.
  2. `gr_campaign` (campaign ID in referer or `custom_attributes['gr_campaign']`) → `source: referral_param`, `confidence: medium`.
  3. `utm_campaign` (exact case-insensitive match against a tracking link's `utm_campaign` or a campaign name in the same account) → `source: utm_parameter`, `confidence: medium` — **only when unambiguous** (matches exactly 1 campaign).
- **No silent guessing:** if none of the above match (or if `utm_campaign` matches multiple campaigns), **no attribution is created**. GlintReach never attributes a conversation simply because a contact interacted with the brand previously.
- **Cross-account isolation:** tokens and campaign IDs from other accounts are ignored.

## 2. Tracked links
- Created per campaign via `POST /api/v1/accounts/:id/glint_reach/campaigns/:campaign_id/tracking_links`.
- Public redirect `GET /glint_reach/l/:token` atomically increments `click_count` and redirects to `destination_url` with `gr_tid=<token>` plus configured UTM parameters appended.
- When a visitor opens the Chatwoot Web Widget on that landing page, Chatwoot records `additional_attributes['referer']` and `GlintReach::AttributionListener` (on `CONVERSATION_CREATED`) resolves the attribution automatically.

## 3. Verified inbound webhooks
- Endpoint: `POST /glint_reach/webhooks/attribution/:account_id`
- Headers:
  - `X-GlintReach-Timestamp`: Unix timestamp in seconds (must be within ±5 minutes of server time).
  - `X-GlintReach-Signature`: `sha256=<HMAC-SHA256(secret, "#{timestamp}.#{raw_body}")>` (constant-time verified).
- Secret: per-account encrypted `GlintReach::BrandProfile#attribution_webhook_secret` (with `ENV['GLINT_REACH_ATTRIBUTION_WEBHOOK_SECRET']` fallback). Unconfigured accounts return `401`.
- Replay & idempotency: `external_event_id` is required and unique per account; duplicate deliveries return `200 { status: "duplicate" }`.

## 4. Provider API boundaries
- LinkedIn's self-serve *Share on LinkedIn* API does **not** provide comment/DM webhooks or click-level user identity. GlintReach does **not** claim direct LinkedIn comment or DM ingestion; attribution relies solely on tracked links, referral/UTM parameters, and verified webhooks.

## 5. Permissions & UI
- **Chatwoot Conversation Sidebar (`ContactPanel.vue`):** `<GlintReachAttributionPanel>` inside a `<woot-feature-toggle feature-key="glint_reach">` accordion. Any agent with `ConversationPolicy#show?` access to the conversation can view read-only campaign attribution; only administrators see the **Open campaign** navigation link.
- **Inbox filtering:** `ConversationFinder` accepts optional `glint_reach_campaign_id` (active only when `glint_reach` is enabled), leaving default inbox behavior completely unchanged.
- **Content Studio:** **Tracked links** panel and **Attributed enquiries** panel with source filters and direct links into Chatwoot conversations.
