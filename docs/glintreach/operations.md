# GlintReach Operations, Release Notes & Recovery Runbook (Phase 11)

## 1. Release summary (Phases 00–11)
GlintReach is implemented as a feature-flagged (`glint_reach`), account-scoped product module inside this Chatwoot fork:
- **Phase 00–01:** Architecture baseline, `GlintReach` namespace, feature flag, admin policy, sidebar & shell.
- **Phase 02–03:** Campaigns, content items, variants, account Brand Profile, and Content Studio.
- **Phase 04:** Provider-neutral AI generation layer (`config/llm.yml` `glint_reach_generation`, `ruby_llm` adapter, schema validation, async `GenerationJob`).
- **Phase 05:** Campaign creative assets on Active Storage with byte-level type sniffing, ImageMagick dimension checks, and 5-minute expiring signed URLs.
- **Phase 06:** Review & approval workflow (no self-approval, SHA-256 content digest), timezone-explicit scheduling, and minute-level `sidekiq-cron` dispatcher (`FOR UPDATE SKIP LOCKED`).
- **Phase 07:** Social OAuth 2.0 + PKCE with server-side single-use state, HttpOnly browser-binding cookie, mandatory Active Record Encryption, capability model, and LinkedIn personal-profile adapter.
- **Phase 08:** Provider-neutral publishing engine (`Runner`, no DB locks across HTTP), LinkedIn `/rest/posts` + `/rest/images` adapter, bounded transient retries, `ambiguous` timeout protection, and manual `retry_publish`.
- **Phase 09:** Chatwoot conversation attribution (`TrackingLink` `/glint_reach/l/:token`, `AttributionListener` on `CONVERSATION_CREATED`, HMAC-signed inbound webhook, `ContactPanel.vue` sidebar, `ConversationFinder` filter).
- **Phase 10:** Campaign analytics & reporting across Social performance, Chatwoot engagement, and explicit Business outcomes, daily `SyncMetricsJob`, and formula-safe CSV export.
- **Phase 11:** Security audit (Brakeman), SQL-subquery & batched CSV performance hardening, concurrent composite publication index, structured token-free failure logging, parameter filter hardening, and operator runbook.

---

## 2. Deployment & environment checklist

### Required environment variables
- `FRONTEND_URL`: public HTTPS origin of Chatwoot (used for OAuth callback URLs and tracked link short URLs).
- Active Record Encryption keys (generated with `bundle exec rails db:encryption:init`, **mandatory** for Social OAuth):
  - `ACTIVE_RECORD_ENCRYPTION_PRIMARY_KEY`
  - `ACTIVE_RECORD_ENCRYPTION_DETERMINISTIC_KEY`
  - `ACTIVE_RECORD_ENCRYPTION_KEY_DERIVATION_SALT`
- Optional overrides:
  - `GLINT_REACH_LINKEDIN_API_VERSION` (default `202609`, format `YYYYMM`)
  - `GLINT_REACH_LINKEDIN_VISIBILITY` (`PUBLIC` default; set `CONNECTIONS` for restricted test accounts)
  - `GLINT_REACH_ATTRIBUTION_WEBHOOK_SECRET` (fallback when per-account `BrandProfile#attribution_webhook_secret` is unset)
  - `GLINT_REACH_LINKEDIN_WEBHOOK_SECRET` (required to verify incoming `POST /glint_reach/webhooks/social/linkedin` `X-LI-Signature` HMAC-SHA256 events once LinkedIn Community Management API approval is granted)

### Super Admin → Installation Config
- **AI generation:** `CAPTAIN_OPEN_AI_API_KEY` (and optional `CAPTAIN_OPEN_AI_ENDPOINT`).
- **LinkedIn OAuth:** `GLINT_REACH_LINKEDIN_CLIENT_ID`, `GLINT_REACH_LINKEDIN_CLIENT_SECRET` (callback: `{FRONTEND_URL}/glint_reach/oauth/linkedin/callback`).
- **Meta (Facebook Pages & Instagram Business) OAuth:** `GLINT_REACH_META_APP_ID`, `GLINT_REACH_META_APP_SECRET` (callbacks: `{FRONTEND_URL}/glint_reach/oauth/facebook/callback`, `{FRONTEND_URL}/glint_reach/oauth/instagram/callback`; webhook: `{FRONTEND_URL}/glint_reach/webhooks/social/facebook` & `.../instagram`).
- **X OAuth:** `GLINT_REACH_X_CLIENT_ID`, `GLINT_REACH_X_CLIENT_SECRET` (callback: `{FRONTEND_URL}/glint_reach/oauth/x/callback`).
- **TikTok OAuth:** `GLINT_REACH_TIKTOK_CLIENT_KEY`, `GLINT_REACH_TIKTOK_CLIENT_SECRET` (callback: `{FRONTEND_URL}/glint_reach/oauth/tiktok/callback`).

### Sidekiq queues & cron
Ensure Sidekiq processes both `scheduled_jobs` and `medium` queues, and `sidekiq-cron` loads `config/schedule.yml`:
- `glint_reach_dispatch_due_schedules_job` (`* * * * *`)
- `glint_reach_verify_social_accounts_job` (`0 3 * * *`)
- `glint_reach_sync_metrics_job` (`0 4 * * *`)
- `glint_reach_sync_interactions_job` (`*/10 * * * *`) — pulls social comments for accounts with `conversation_sync_enabled` and required provider scopes; skips safely otherwise

---

## 3. Feature flag & kill-switch procedure
- Enable per account in Super Admin (or Rails console: `Account.find(id).enable_features!(:glint_reach)`).
- **Instant disable:** `Account.find(id).disable_features!(:glint_reach)`.
  - Every GlintReach API endpoint immediately returns `403`.
  - `AttributionListener`, `ConversationFinder`'s campaign filter, `GenerationJob`, `PublishScheduledJob`, and `SyncMetricsJob` become safe no-ops for that account.
  - Existing Chatwoot conversations, inboxes, contacts, attachments, and webhooks continue uninterrupted.

---

## 4. Database migrations & rollback considerations
- All GlintReach migrations are **additive** (`glint_reach_*` tables and one concurrent index) and do not modify existing Chatwoot tables.
- Standard deploy: run `bundle exec rails db:migrate` before booting new app instances.
- **Rollback:**
  - Safe code rollback does **not** require dropping tables — disable the `:glint_reach` feature flag first to preserve user data.
  - If a schema rollback is ever required in a non-production environment, roll back only the Phase 02–11 `glint_reach_*` migrations in reverse timestamp order; existing Chatwoot tables are untouched.

---

## 5. Operational runbook: recovering stuck or failed jobs

All publishing and scheduling failures log structured, token-free warnings prefixed with `[GlintReach]`.

### Stuck AI generation (`status: generating` > 10 min)
- Automatic: `GlintReach::Generators::Enqueuer` expires any generation stuck in `generating` for > 10 minutes as `failed (timeout)` on the next request for that target.
- Manual inspection: `GlintReach::Generation.generating.where(started_at: ...10.minutes.ago)`.

### Stuck dispatching schedule (`status: dispatching` > 15 min)
- Automatic: `DispatchDueSchedulesJob` calls `PublishScheduledJob#recover_stale` every minute, returning stuck rows to `pending` up to `MAX_ATTEMPTS = 3`, then failing with `dispatch_timeout`. It **never** resets a schedule whose publication is already `published` or `ambiguous`.

### Ambiguous LinkedIn publication (`status: ambiguous`)
- Cause: read timeout or dropped connection *after* `POST /rest/posts` was sent (LinkedIn does not support idempotency keys).
- Recovery:
  1. Have the account admin check the connected LinkedIn profile to see whether the post went live.
  2. If it **did not** post, click **Retry publish** in Content Studio and confirm the ambiguous-retry dialog (`confirm_ambiguous: true`).
  3. If it **did** post, leave it as-is or record the confirmed URL manually; do not retry.

### Expired or revoked social credentials
- HTTP 401 during publishing or daily `VerifySocialAccountsJob` immediately marks the `SocialAccount` as `revoked` and wipes stored tokens.
- Recovery: reconnect the account in **GlintReach → Social Accounts**, then retry any failed publications.

---

## 6. Explicit remaining release blockers (pre-go-live)
1. **Live LinkedIn OAuth & publishing verification:** blocked in this environment because no real LinkedIn developer app credentials (`GLINT_REACH_LINKEDIN_CLIENT_ID` / `GLINT_REACH_LINKEDIN_CLIENT_SECRET`) are configured. Run the opt-in live test (`GLINT_REACH_LIVE_PUBLISH=1`) and manual QA against a restricted test account (`GLINT_REACH_LINKEDIN_VISIBILITY=CONNECTIONS`) before enabling for customers.
2. **Production Active Record Encryption keys:** must be provisioned in the target environment (`ACTIVE_RECORD_ENCRYPTION_*`); without them, social OAuth is intentionally disabled.
3. **Live AI generation verification:** no `CAPTAIN_OPEN_AI_API_KEY` was configured in this dev environment; run `GLINT_REACH_LIVE_AI=1` or manual QA once a key is set.
4. **Thumbnail rendering (`libvips`):** confirm `libvips` is installed on production app/worker hosts (standard Chatwoot requirement).
5. **Upstream Rails 7.2 EOL:** Brakeman flags upstream Chatwoot's Rails 7.2.3.1; upgrading Rails is an upstream fork maintenance task outside GlintReach scope.
