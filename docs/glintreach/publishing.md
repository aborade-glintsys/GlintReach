# GlintReach Publishing Engine & LinkedIn Adapter (Phase 08)

Publishes approved, scheduled content variants through one live social provider: **LinkedIn (personal member profiles)** via LinkedIn's official `/rest/posts` and `/rest/images` REST APIs. No other platform is enabled until LinkedIn passes live verification.

## 1. Architecture
- **Provider-neutral interface (`app/services/glint_reach/publishers/`):**
  - `Base` — `validate`, `publish -> Result(external_post_id, external_post_url, metadata)`, `fetch_status`, `supports_idempotency_key?`.
  - `Linkedin` — first live adapter (`REGISTRY = { 'linkedin' => 'GlintReach::Publishers::Linkedin' }`).
  - `Runner` — shared 3-phase execution engine used by both `PublishScheduledJob` and `PublishPublicationJob`:
    1. Short DB transaction (locks `variant` → `schedule` → `publication`): idempotent claim, full revalidation (feature flag, active campaign, approval digest, connected unexpired social account, capability validation), increment attempt count, mark `publishing`.
    2. Outbound HTTP call **outside any DB transaction** (no row locks held across network I/O).
    3. Short DB transaction: append attempt to `attempt_history`, record confirmed `external_post_id` & `published` status, or classify failure.
- **Publication record (`glint_reach_publications`):**
  - Links `account_id`, `campaign_id`, `content_variant_id`, `social_account_id`, `schedule_id`, `approval_id`, `requested_by_id`.
  - Statuses: `queued`, `publishing`, `published`, `failed`, `ambiguous`.
  - Partial unique indexes: at most one publication per `schedule_id`, and at most one `published` publication per `content_variant_id`.
  - Never marked `published` without a confirmed `external_post_id` (`x-restli-id` header from LinkedIn).

## 2. Idempotency, retries & ambiguous outcomes
LinkedIn's `POST /rest/posts` endpoint **does not support an idempotency key**, so exactly-once delivery cannot be guaranteed across mid-flight timeouts. GlintReach handles this explicitly:
- **Duplicate job deliveries:** blocked by the unique `schedule_id` index and atomic `queued`/`dispatching` claim check.
- **Transient errors (`429 RateLimited`, `5xx TransientError`, TCP connection refused, image upload failure before `/rest/posts`):** bounded automatic retries up to **3 attempts** with exponential backoff (or `Retry-After` capped at 15 min) via `PublishPublicationJob`.
- **Permanent errors (`401 AuthExpired`, `403 PermissionDenied`, `400/422 ValidationError`):** fail immediately with no retry. HTTP `401` also marks the `SocialAccount` as `revoked` and clears stored tokens.
- **Ambiguous outcomes (read timeout or connection drop *after* `POST /rest/posts` was sent, or missing `x-restli-id` header):** marked `ambiguous` with **no automatic retry**. An administrator must check LinkedIn first and explicitly confirm (`confirm_ambiguous: true`) before retrying via `POST .../retry_publish`.

## 3. LinkedIn API details & SSRF safety
- Endpoints:
  - `POST https://api.linkedin.com/rest/images?action=initializeUpload` (for single-image posts)
  - `PUT {uploadUrl}` — validated to be `HTTPS` on `*.linkedin.com` or `*.licdn.com` before sending image bytes from Active Storage (`blob.open`)
  - `POST https://api.linkedin.com/rest/posts`
- Headers: `Authorization: Bearer <token>`, `Linkedin-Version: <GLINT_REACH_LINKEDIN_API_VERSION or 202609>`, `X-Restli-Protocol-Version: 2.0.0`.
- Visibility: `PUBLIC` by default, or `CONNECTIONS` when `GLINT_REACH_LINKEDIN_VISIBILITY=CONNECTIONS` is set.
- Limits enforced before HTTP: text ≤ 3,000 chars, ≤ 1 image, `JPEG`/`PNG`/`GIF` only, `w_member_social` scope present, token unexpired.

## 4. Testing in a restricted account & enabling live publishing
1. Complete Phase 07 setup (`ACTIVE_RECORD_ENCRYPTION_*`, `FRONTEND_URL`, `GLINT_REACH_LINKEDIN_CLIENT_ID`, `GLINT_REACH_LINKEDIN_CLIENT_SECRET`, and a connected LinkedIn test account).
2. For restricted testing without posting publicly, set:
   ```sh
   export GLINT_REACH_LINKEDIN_VISIBILITY=CONNECTIONS
   ```
3. Optional live integration spec (posts one `CONNECTIONS`-only test post):
   ```sh
   GLINT_REACH_LIVE_PUBLISH=1 \
   GLINT_REACH_LINKEDIN_ACCESS_TOKEN=... \
   GLINT_REACH_LINKEDIN_MEMBER_ID=... \
   ACTIVE_RECORD_ENCRYPTION_PRIMARY_KEY=... \
   ACTIVE_RECORD_ENCRYPTION_DETERMINISTIC_KEY=... \
   ACTIVE_RECORD_ENCRYPTION_KEY_DERIVATION_SALT=... \
   bundle exec rspec spec/services/glint_reach/publishers/linkedin_live_spec.rb
   ```
4. For production live publishing, unset `GLINT_REACH_LINKEDIN_VISIBILITY` (or set `PUBLIC`), ensure Sidekiq is running both `scheduled_jobs` and `medium` queues, and verify `GLINT_REACH_LINKEDIN_API_VERSION` matches a currently active LinkedIn version (`YYYYMM`).
