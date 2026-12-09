# GlintReach API (Phases 02–10)

Base path: `/api/v1/accounts/:account_id/glint_reach`

Every endpoint requires:
- An authenticated user who is an **administrator** of `:account_id` (otherwise `401`).
- The `glint_reach` feature enabled on the account (otherwise `403`).
- Access-token requests additionally need the account's `api_and_webhooks` feature (Chatwoot default).

All records are looked up through `Current.account`, so IDs from another account return `404`.
`account_id`, `created_by_id` and `status` are never accepted from request bodies.

Errors follow Chatwoot conventions: validation/transition errors `422`
`{ "message": "...", "attributes": [...] }`; locked campaign or bad filter `422 { "error": "..." }`;
missing record `404`.

Swagger sources: `swagger/paths/application/glint_reach/`, `swagger/definitions/resource/glint_reach_*.yml`.
Regenerate JSON with `bundle exec rake swagger:build` (see "Known limitations").

## Brand profile (Phase 03)
| Method | Path | Body | Notes |
| --- | --- | --- | --- |
| GET | `/brand_profile` | – | `{ brand_profile: {...} }` or `{ brand_profile: null }` when none exists |
| PUT | `/brand_profile` | `{ brand_profile: { name, description, website_url, products_services, target_audience, geographic_market, preferred_languages: [], voice_and_tone, messaging_guidelines, prohibited_claims, approved_ctas: [] } }` | Creates on first save, then updates. One profile per account |

Validation: `name` is required (max 255). Long text fields max 5,000. `website_url` must be absolute
http/https without credentials (max 2,048) and is **never fetched**. `preferred_languages` holds at
most 10 codes like `en` or `pt-BR`. `approved_ctas` holds at most 20 entries of 100 characters each.
Lists are trimmed and de-duplicated.

## Campaigns
| Method | Path | Body / params | Notes |
| --- | --- | --- | --- |
| GET | `/campaigns` | `page`, `status`, `search` | 25/page, `updated_at desc`; archived hidden unless `status=archived`. Returns `{ meta: { count, current_page }, payload: [...] }` |
| POST | `/campaigns` | `{ campaign: { name, objective, brief, target_audience, starts_at, ends_at } }` | Created as `draft`; creator = current user |
| GET | `/campaigns/:id` | – | Includes `content_items[].variants[]` |
| PATCH | `/campaigns/:id` | same as create | `422` if `completed`/`archived` |
| DELETE | `/campaigns/:id` | – | **Archives** (from draft/paused/completed); `422` from active |
| POST | `/campaigns/:id/transition` | `{ status }` | See lifecycle |

`objective`: `awareness | engagement | traffic | leads | sales`

Phase 03 brief fields (create/update): `offer` (max 5,000), `key_message` (max 5,000),
`desired_action` (max 255), and `channels: []`, a subset of
`facebook | instagram | linkedin | x | tiktok`.

## Content items (`/campaigns/:campaign_id/content_items`)
| Method | Path | Body |
| --- | --- | --- |
| POST | `/` | `{ content_item: { title, content_type } }` |
| PATCH | `/:id` | same |
| DELETE | `/:id` | hard delete (and its variants) |
| POST | `/:id/transition` | `{ status }` |

`content_type`: `post | image | video | carousel | story`. All writes return `422` when the
campaign is `completed` or `archived`.

## Variants (`/campaigns/:campaign_id/content_items/:content_item_id/variants`)
| Method | Path | Body |
| --- | --- | --- |
| POST | `/` | `{ variant: { platform, body, call_to_action, hashtags: [] } }` |
| PATCH | `/:id` | same |
| DELETE | `/:id` | hard delete |
| POST | `/:id/transition` | `{ status }` |

`platform`: `facebook | instagram | linkedin | x | tiktok` (labels only; no integration).
One variant per platform per content item. Hashtags: max 30, letters/digits/underscore,
stored without `#`, de-duplicated.

## AI generations (Phase 04)
| Method | Path | Body | Notes |
| --- | --- | --- | --- |
| GET | `/campaigns/:campaign_id/generations` | – | `{ payload: [generation] }`, 20 most recent |
| POST | `/campaigns/:campaign_id/generations` | `{ generation: { kind, content_item_id, content_variant_id, count, instruction, platforms: [] } }` | `202` with the queued generation. `422 { error }` when AI is not configured, the campaign is locked, the target is missing/approved/from another campaign, the instruction is missing or > 500 chars, or the same target is already running |
| GET | `/generations/:id` | – | Poll status; scoped to `Current.account` |

`kind`: `strategy | content_plan | content_item | variants | rewrite | suggestions`.
`variants` needs `content_item_id`; `rewrite`/`suggestions` need `content_variant_id`.
Generation fields: `id, campaign_id, content_item_id, content_variant_id, kind, status
(queued|generating|completed|failed), options, result, error_code, error_message, provider, model,
input_tokens, output_tokens, requested_by_id, started_at, completed_at, created_at, updated_at`.
Prompts are never returned or stored. Campaigns now include `strategy`; content items and variants
include `generation_id`. The shell includes `ai_configured`. Details: [ai-layer.md](ai-layer.md).

## Assets (Phase 05)
| Method | Path | Body | Notes |
| --- | --- | --- | --- |
| GET | `/campaigns/:campaign_id/assets` | – | `{ meta: { count, current_page }, payload: [asset] }`, 50 per page, newest first |
| POST | `/campaigns/:campaign_id/assets` | multipart `file`, optional `alt_text` | Validated from the bytes; `422 { message, attributes }` on failure |
| GET | `/campaigns/:campaign_id/assets/:id` | – | Fresh expiring URLs |
| PATCH | `/campaigns/:campaign_id/assets/:id` | multipart `file` and/or `alt_text` | Replacement keeps variant links |
| DELETE | `/campaigns/:campaign_id/assets/:id` | – | Removes links and purges the blob |
| PUT | `/campaigns/:campaign_id/content_items/:content_item_id/variants/:variant_id/assets` | `{ asset_ids: [] }` | Replaces the ordered list (≤ 10, same campaign); empty list clears. Returns the variant |

Asset fields: `id, campaign_id, filename, content_type, byte_size, width, height, alt_text, url,
thumbnail_url, url_expires_in, uploaded_by_id, created_at, updated_at`. Variants now include
`asset_ids` and `assets` (`id, alt_text, thumbnail_url`). Writes on locked campaigns return 422.
Details: [assets.md](assets.md).

## Review and scheduling (Phase 06)
Base: `/campaigns/:campaign_id/content_items/:content_item_id/variants/:id`. All POSTs accept `lock_version`
and return the variant. Errors: `403 { error }` for self-review; `409 { error }` for invalid transitions,
stale `lock_version`, a locked campaign, stale or missing approval, invalid schedule time, or dispatch already started;
`422` for validation errors (for example missing feedback).

| Method | Path | Body |
| --- | --- | --- |
| POST | `/submit` | – |
| POST | `/withdraw` | – |
| POST | `/review` | `{ decision: approved\|changes_requested, feedback }` |
| POST | `/reopen` | – |
| POST | `/schedule` | `{ date: YYYY-MM-DD, time: HH:MM, timezone: IANA, social_account_id? }` (also reschedules) |
| POST | `/retry_publish` | `{ confirm_ambiguous?, social_account_id?, lock_version? }` (retries a failed variant, preserving history) |
| GET | `/publications` | Publication history & per-attempt log, newest first |
| POST | `/cancel_schedule` | – |
| GET | `/approvals` | Approval history, newest first |

| Method | Path | Notes |
| --- | --- | --- |
| GET | `/glint_reach/calendar?from&to&timezone&status[]&campaign_id` | Schedules (not cancelled) between the start of `from` and the end of `to` in `timezone`; range ≤ 62 days |
| GET | `/glint_reach/approvals?page` | Variants `in_review`, oldest submission first, 25 per page |

Variant JSON adds `lock_version`, `editable`, `submitted_by_id`, `submitted_at`, `permissions`
(`edit, submit, withdraw, review, reopen, schedule, cancel_schedule`), `latest_approval` and `schedule`
(`status, scheduled_at, scheduled_at_iso, timezone, error_code, error_message, attempts`). The shell adds
`timezone` (the account reporting zone as IANA, or null). The Phase 02 `/transition` endpoint now supports
only `draft→in_review`, `changes_requested→in_review`, `in_review→draft` and `approved|failed→draft`
(through the workflow); other moves return 409. Variant JSON also includes `latest_publication` and `permissions.retry_publish`; schedule JSON includes `social_account_id`. Details: [workflow.md](workflow.md) and [publishing.md](publishing.md).

## Social accounts and OAuth (Phase 07)
| Method | Path | Body | Notes |
| --- | --- | --- | --- |
| GET | `/social_providers` | – | Registered providers with `configured`, `encryption_configured`, `connectable`, `required_scopes`, `approval_notes`, and `capabilities` |
| GET | `/social_accounts` | – | Connected social accounts for `Current.account` (metadata, status, scopes, expiry, capabilities). **Tokens are never returned** |
| POST | `/social_accounts/authorize` | `{ provider }` | Starts OAuth: creates a single-use server-side state + PKCE pair, sets an `HttpOnly`, `SameSite=Lax` browser-binding cookie, and returns `{ url }`. Returns `422` when credentials or Active Record Encryption keys are missing |
| DELETE | `/social_accounts/:id` | – | Best-effort provider revoke, wipes stored tokens and marks status `revoked`. Cross-account IDs return `404` |
| GET (top-level) | `/glint_reach/oauth/:provider/callback` | – | Validates state + browser cookie + admin/flag, exchanges code, verifies ID token & scopes, upserts the account and redirects to Social Accounts with `?oauth=...` |

Details, provider comparison, setup and external approval prerequisites: [social-providers.md](social-providers.md).

## Tracking links & campaign attribution (Phase 09)
| Method | Path | Access | Notes |
| --- | --- | --- | --- |
| GET / POST / DELETE | `/campaigns/:campaign_id/tracking_links(/:id)` | Admin + flag | Create, list and remove campaign tracked links |
| GET | `/attributions?campaign_id=&source=&confidence=&page=` | Admin + flag | List campaign-attributed Chatwoot conversations |
| GET | `/conversations/:display_id/attribution` | Account member (`ConversationPolicy#show?`) + flag | Read-only campaign context for the conversation sidebar (`can_open_campaign` true only for admins) |
| GET (public) | `/glint_reach/l/:token` | Public | Increments `click_count` and redirects to `destination_url` with `gr_tid` + UTMs |
| POST (webhook) | `/glint_reach/webhooks/attribution/:account_id` | HMAC-SHA256 signed | Verified inbound attribution with ±5 min timestamp check and `external_event_id` deduplication |

Chatwoot's standard `ConversationFinder` also supports optional `glint_reach_campaign_id` when `glint_reach` is enabled. Details: [attribution.md](attribution.md).

## Analytics & business outcomes (Phase 10)
| Method | Path | Notes |
| --- | --- | --- |
| GET | `/analytics?from&to&timezone&campaign_id&social_account_id&page` | Overview across Social performance, Chatwoot engagement, and Business outcomes + paginated campaign and publication breakdowns. Max 366-day range; missing metrics return `null` |
| GET | `/analytics/export?...` | UTF-8 CSV download with formula-injection neutralization (`"Unavailable"` for missing provider metrics) |
| GET / POST | `/campaigns/:campaign_id/outcomes` | List and record explicit business outcomes (`qualified_lead`, `demo_booked`, `conversion`, optional `conversation_display_id`, `notes`) |

Full metric dictionary: [metrics.md](metrics.md).

## Lifecycle
| Record | Transitions |
| --- | --- |
| Campaign | draft→active/archived · active→paused/completed · paused→active/completed/archived · completed→archived |
| Content item | draft→ready/archived · ready→draft/archived |
| Variant | See [workflow.md](workflow.md) (Phase 06) |
