# GlintReach Social Developer App Setup Guide

This guide explains how an installation administrator creates Developer Apps on **LinkedIn**, **Meta (Facebook Pages & Instagram Business)**, **X**, and **TikTok**, and configures them in Chatwoot **Super Admin → Settings → GlintReach** (`/super_admin/app_config?config=glint_reach`).

> **How it works:** You create **one** Developer App per platform for your entire Chatwoot installation. End users in any Chatwoot account then simply click **Connect** under **GlintReach → Social Accounts** and authorize their own social profiles—their tokens and data remain strictly isolated per account.

---

## Prerequisites

1. **Active Record Encryption keys** must be set in your environment (`.env` in dev, secrets manager in production):
   ```bash
   bundle exec rails db:encryption:init
   ```
   Set `ACTIVE_RECORD_ENCRYPTION_PRIMARY_KEY`, `ACTIVE_RECORD_ENCRYPTION_DETERMINISTIC_KEY`, and `ACTIVE_RECORD_ENCRYPTION_KEY_DERIVATION_SALT`, then restart Rails.
2. **Load GlintReach Installation Config keys** into your database (run once after upgrading):
   ```bash
   bundle exec rails runner "ConfigLoader.new.process; GlobalConfig.clear_cache"
   ```
3. Replace **`{FRONTEND_URL}`** below with your Chatwoot origin:
   - Local development: `http://127.0.0.1:8001` (or `http://localhost:3000`)
   - Production: `https://your-chatwoot-domain.com` *(HTTPS is required by Meta, X, and TikTok in production)*

---

## Quick Reference

| Platform | Super Admin Installation Config Keys | OAuth Callback URL | Optional Webhook URL |
| --- | --- | --- | --- |
| **LinkedIn** | `GLINT_REACH_LINKEDIN_CLIENT_ID`, `GLINT_REACH_LINKEDIN_CLIENT_SECRET` | `{FRONTEND_URL}/glint_reach/oauth/linkedin/callback` | `{FRONTEND_URL}/glint_reach/webhooks/social/linkedin` |
| **Facebook Pages** | `GLINT_REACH_META_APP_ID`, `GLINT_REACH_META_APP_SECRET` | `{FRONTEND_URL}/glint_reach/oauth/facebook/callback` | `{FRONTEND_URL}/glint_reach/webhooks/social/facebook` |
| **Instagram Business** | `GLINT_REACH_META_APP_ID`, `GLINT_REACH_META_APP_SECRET` | `{FRONTEND_URL}/glint_reach/oauth/instagram/callback` | `{FRONTEND_URL}/glint_reach/webhooks/social/instagram` |
| **X (Twitter)** | `GLINT_REACH_X_CLIENT_ID`, `GLINT_REACH_X_CLIENT_SECRET` | `{FRONTEND_URL}/glint_reach/oauth/x/callback` | *(Uses polling via `SyncInteractionsJob`)* |
| **TikTok** | `GLINT_REACH_TIKTOK_CLIENT_KEY`, `GLINT_REACH_TIKTOK_CLIENT_SECRET` | `{FRONTEND_URL}/glint_reach/oauth/tiktok/callback` | — |

---

## 1. LinkedIn (Self-Serve — Fastest to Test)

1. Open the **[LinkedIn Developer Portal](https://www.linkedin.com/developers/apps)** and click **Create app**.
2. Enter your **App Name**, link a **LinkedIn Company Page**, upload a logo, and click **Create app**.
3. Go to the **Products** tab and request access to:
   - **Sign In with LinkedIn using OpenID Connect** *(instant)*
   - **Share on LinkedIn** *(instant — enables publishing to personal member profiles)*
   - *(Optional, for Organization Page comment sync & two-way replies)* **Community Management API** *(requires LinkedIn review for `r_organization_social` and `w_organization_social`)*
4. Go to the **Auth** tab:
   - Under **OAuth 2.0 settings → Authorized redirect URLs for your app**, add:
     ```
     {FRONTEND_URL}/glint_reach/oauth/linkedin/callback
     ```
   - Copy **Client ID** and **Primary Client Secret**.
5. Open Chatwoot **Super Admin → Installation Config** (`/super_admin/installation_configs`) and save:
   - `GLINT_REACH_LINKEDIN_CLIENT_ID`
   - `GLINT_REACH_LINKEDIN_CLIENT_SECRET`
6. *(Optional for real-time webhooks once Community Management API is approved)* Set `GLINT_REACH_LINKEDIN_WEBHOOK_SECRET` in your environment and point LinkedIn webhooks to `{FRONTEND_URL}/glint_reach/webhooks/social/linkedin`.

---

## 2. Meta (Covers Both Facebook Pages & Instagram Business)

One Meta App powers both **Facebook** and **Instagram** in GlintReach.

1. Open **[Meta for Developers](https://developers.facebook.com/apps/)** and click **Create App**.
2. Select **Other → Business** (or **Authenticate and request data from users with Facebook Login**), enter your App Name and Business Portfolio, and create the app.
3. Add these products to your app:
   - **Facebook Login for Business**
   - **Webhooks** *(optional, for real-time comment ingestion)*
4. Under **Facebook Login for Business → Settings → Valid OAuth Redirect URIs**, add **both**:
   ```
   {FRONTEND_URL}/glint_reach/oauth/facebook/callback
   {FRONTEND_URL}/glint_reach/oauth/instagram/callback
   ```
5. Under **App Review → Permissions and Features**, configure the permissions below *(works immediately in Development Mode for app admins/testers; submit for Meta App Review before public users can connect)*:
   - **Facebook Pages:** `pages_show_list`, `pages_read_engagement`, `pages_manage_posts` *(plus `pages_manage_engagement` for comment sync and two-way replies)*
   - **Instagram Business:** `instagram_basic`, `instagram_content_publish`, `pages_show_list` *(plus `instagram_manage_comments` for comment sync and two-way replies)*
   - *Requirement:* The Instagram account must be an **Instagram Business or Creator** account linked to a Facebook Page.
6. *(Optional for real-time comment webhooks)* Under **Webhooks**, subscribe Page `feed` and Instagram `comments` to:
   - `{FRONTEND_URL}/glint_reach/webhooks/social/facebook`
   - `{FRONTEND_URL}/glint_reach/webhooks/social/instagram`
   *(GlintReach verifies Meta's `X-Hub-Signature-256` header using `GLINT_REACH_META_WEBHOOK_SECRET` if set, or falls back to `GLINT_REACH_META_APP_SECRET`.)*
7. Open **App Settings → Basic**, copy **App ID** and **App Secret**, and save them in Chatwoot **Super Admin → Installation Config**:
   - `GLINT_REACH_META_APP_ID`
   - `GLINT_REACH_META_APP_SECRET`

---

## 3. X (Twitter)

1. Open the **[X Developer Portal](https://developer.x.com/en/portal/dashboard)** and create a **Project** and **App**.
2. Open your App → **User authentication settings → Set up**:
   - **App permissions:** `Read and write`
   - **Type of App:** `Web App, Automated App or Bot` (Confidential client)
   - **Callback URI / Redirect URL:**
     ```
     {FRONTEND_URL}/glint_reach/oauth/x/callback
     ```
   - **Website URL:** `{FRONTEND_URL}`
3. Save and immediately copy your **OAuth 2.0 Client ID** and **Client Secret** *(X displays the Client Secret only once)*.
4. Save them in Chatwoot **Super Admin → Installation Config**:
   - `GLINT_REACH_X_CLIENT_ID`
   - `GLINT_REACH_X_CLIENT_SECRET`

---

## 4. TikTok

1. Open **[TikTok for Developers](https://developers.tiktok.com/)** → **Manage apps → Connect a new app**.
2. Enter your App Name, category, and icon, then under **Add products** enable:
   - **Login Kit**
   - **Content Posting API** *(enable Direct Post / Photo posting)*
3. Under **Login Kit → Redirect URI**, add:
   ```
   {FRONTEND_URL}/glint_reach/oauth/tiktok/callback
   ```
   *(TikTok requires HTTPS in production; use a TikTok Sandbox app for testing before submitting for TikTok App Review.)*
4. Ensure the scopes **`user.info.basic`** and **`video.publish`** are added to your app.
5. Copy **Client Key** and **Client Secret**, and save them in Chatwoot **Super Admin → Installation Config**:
   - `GLINT_REACH_TIKTOK_CLIENT_KEY`
   - `GLINT_REACH_TIKTOK_CLIENT_SECRET`

---

## Verifying Setup in GlintReach

1. Open **GlintReach → Social Accounts** (`/app/accounts/<id>/glint-reach/social-accounts`).
2. Each configured provider card will switch from **Setup required** to **Ready** and enable its **Connect** button.
3. Click **Connect** to complete OAuth for your account, then optionally click **Enable conversation sync** on the connected account card to pull post comments into a linked Chatwoot inbox.
