# GlintReach User Manual

**Create once. Reach everywhere.**

GlintReach is your campaign planning, content creation, social publishing, conversation attribution, and analytics workspace built directly into Chatwoot. This manual reflects the live GlintReach interface across all seven modules and the Chatwoot Inbox integration.

---

## Table of Contents

1. [Roles and Permissions](#1-roles-and-permissions)
2. [Navigating GlintReach (Overview)](#2-navigating-glintreach-overview)
3. [Setting Up Your Brand Profile](#3-setting-up-your-brand-profile)
4. [Connecting Social Accounts & Conversation Sync](#4-connecting-social-accounts--conversation-sync)
5. [Creating Campaigns and Tracked Links](#5-creating-campaigns-and-tracked-links)
6. [Creating Content in Content Studio](#6-creating-content-in-content-studio)
7. [Reviewing, Approving, and Scheduling Posts (Calendar)](#7-reviewing-approving-and-scheduling-posts-calendar)
8. [Managing Campaign Enquiries in Your Chatwoot Inbox](#8-managing-campaign-enquiries-in-your-chatwoot-inbox)
9. [Measuring Results in Analytics](#9-measuring-results-in-analytics)
10. [Troubleshooting and FAQ](#10-troubleshooting-and-faq)

---

## 1. Roles and Permissions

GlintReach uses your existing Chatwoot account roles and keeps every account's data strictly isolated:

| Action | Administrator | Agent |
| --- | :---: | :---: |
| View Overview, Brand Profile, Campaigns, Content Studio, Calendar, Analytics | Yes | Yes |
| Create/Edit Brand Profile, Campaigns, Briefs, Assets, and Drafts | Yes | No |
| Use AI Assistant (Strategy, Plan, Channel Versions, Rewrite, Suggestions) | Yes | No |
| Submit for Review / Approve / Request Changes / Schedule / Retry Publish | Yes | No |
| Connect, Disconnect, or Configure Conversation Sync on Social Accounts | Yes | No |
| Create or Remove Tracked Links | Yes | No |
| View **Campaign attribution** in Chatwoot Conversations | Yes | Yes |
| Record Business Outcomes (`Qualified lead`, `Booked demo`, `Conversion`) | Yes | Yes |
| Export Analytics CSV | Yes | Yes |

> **Two-person approval rule:** The administrator who submits a post for review cannot approve that same submission. Another administrator must review and approve it before it can be scheduled.

---

## 2. Navigating GlintReach (Overview)

When GlintReach is enabled for your account, click **GlintReach** in the left Chatwoot sidebar.

The **Overview** page (`/glint-reach/overview`) displays **Available** cards with **Open** links to every module (also accessible directly from the left sidebar):

1. **Brand Profile** — Describe your brand, audience, voice, and claims to avoid.
2. **Campaigns** — Plan campaigns and track them from draft to publish.
3. **Content Studio** — Create and refine posts for each channel.
4. **Calendar** — See scheduled and published posts over time and review pending approvals.
5. **Social Accounts** — Connect the social profiles you publish to and configure conversation sync.
6. **Analytics** — Measure how campaigns perform and what they bring in.

---

## 3. Setting Up Your Brand Profile

Go to **GlintReach → Brand Profile**. If none exists yet, click **Create brand profile** (or **Edit** to update an existing profile).

Complete the four sections and click **Save**:

1. **Brand**
   - **Brand name \*** *(required)*
   - **Website** *(optional; saved for reference only—GlintReach never visits external URLs)*
2. **About**
   - **Description** *(up to 5,000 characters)*
   - **Products and services** *(up to 5,000 characters)*
3. **Audience and market**
   - **Target audience** *(up to 5,000 characters)*
   - **Geographic market** *(up to 5,000 characters)*
   - **Preferred languages** *(select from the **Add a language** dropdown)*
4. **Voice and messaging**
   - **Voice and tone** *(up to 5,000 characters — e.g., "Friendly, confident, no jargon")*
   - **Messaging guidelines** *(up to 5,000 characters)*
   - **Prohibited claims** *(up to 5,000 characters — claims that must never be made)*
   - **Approved calls to action** *(add up to 20 short calls to action; type and press **Enter**)*

---

## 4. Connecting Social Accounts & Conversation Sync

Go to **GlintReach → Social Accounts**.

### Supported Providers & Limits
Under **Supported providers**, inspect each provider's readiness badge (**Ready** or **Setup required**) and publishing limits:
- **LinkedIn**: `text, image` · `3000 characters` · `Up to 1 per post` · `~60 days (reconnect required)`
- **Facebook (Pages)**: `text, image` · `63206 characters` · `Up to 1 per post` · `~60 days (reconnect required)`
- **Instagram (Business)**: `image` · `2200 characters` · `Up to 1 per post` · `~60 days (reconnect required)`
- **X**: `text` · `280 characters` · `0 images` · auto-refreshable OAuth 2.0 token
- **TikTok**: `image` · `2200 characters` · `Up to 1 per post` · auto-refreshable OAuth 2.0 token

> **Setup notice:** If **Setup required** is shown (missing `ACTIVE_RECORD_ENCRYPTION_*` keys or the provider's OAuth credentials in **Super Admin → Installation Config**), the **Connect** button stays disabled until an installation administrator completes setup.

### Connecting, Reconnecting, and Disconnecting
1. Click **Connect LinkedIn**, sign in, and approve all requested permissions.
2. Your profile appears under **Connected accounts** with its status badge (**Connected**, **Expires in X days**, **Expired — reconnect required**, **Missing permissions**, or **Disconnected**) and granted scopes.
3. Click **Reconnect** before the ~60-day token expires so scheduled posts continue uninterrupted.
4. Click **Disconnect** to revoke and remove stored tokens (scheduled posts for that account will not publish until reconnected).

### Enabling Conversation Sync (Direct Comment Pulling)
Each connected account card includes a **Conversation sync** section:
1. Click **Enable conversation sync** to automatically provision a linked Chatwoot inbox (e.g., `GlintReach · LinkedIn (<Account Name>)`).
2. Status indicators:
   - **Active**: Required provider API scopes (such as LinkedIn `r_organization_social`) are granted; new post comments sync every **10 minutes** (or in real time when webhooks are configured). Click **Sync now** to pull immediately.
   - **Waiting for API scopes (`r_organization_social`)**: Sync is enabled and will start automatically as soon as platform app approval is granted and you reconnect with those scopes.
   - **Off**: Sync is paused; click **Disable sync** at any time to turn it off.
3. When write/reply scopes (e.g., `w_organization_social`) are also granted, outgoing non-private agent replies in the linked Chatwoot conversation are posted directly back to the social comment thread.

---

## 5. Creating Campaigns and Tracked Links

Go to **GlintReach → Campaigns** to search campaigns (`Search campaigns`), filter by status (`Filter by status` — defaults to **All except archived**, with options `Draft`, `Active`, `Paused`, `Completed`, `Archived`), or create a new campaign.

### Creating a Campaign Brief
1. Click **New campaign**.
2. Fill in the **Campaign brief**:
   - **Campaign name \*** *(required)*
   - **Objective \*** *(required: `Awareness`, `Engagement`, `Traffic`, `Leads`, or `Sales`)*
   - **Audience** *(up to 10,000 characters)*
   - **Offer** *(up to 5,000 characters)*
   - **Key message** *(up to 5,000 characters)*
   - **Desired action** *(e.g., "Visit the store")*
   - **Channels** *(checkboxes: `Facebook`, `Instagram`, `LinkedIn`, `X`, `TikTok`)*
   - **Start date (optional)** & **End date (optional)**
   - **Notes** *(up to 10,000 characters)*
3. Click **Create campaign**. *(If your Brand Profile is still empty, a reminder banner below the form links straight to **Create brand profile**.)*

> **Note:** Campaigns marked **Completed** or **Archived** are locked against brief edits and AI generation. A campaign must be **Active** for scheduled posts to publish.

### Creating Tracked Links (for Attribution)
1. Open a campaign and go to **Tracked links**.
2. Enter the **Destination URL** (must start with `http://` or `https://`) and optional **UTM source**, **UTM medium**, and **UTM campaign**.
3. Click **Create tracked link**, then click **Copy** to use the short link in your posts or landing pages. Click totals increment automatically.

---

## 6. Creating Content in Content Studio

Go to **GlintReach → Content Studio** and choose a campaign. *(If no campaigns exist yet, Content Studio displays **No campaigns to work on** with a **New campaign** button.)*

### Using the AI Assistant (Optional)
When an installation administrator has configured an AI key in **Super Admin → Captain settings**, the **AI assistant** helps draft content from your saved brief and Brand Profile:
1. Click **Save brief** first (AI always reads the saved brief).
2. **Generate strategy** — produces Positioning, Key messages, Content pillars, and Channel approach.
3. **Generate content plan** (or **Add one piece with AI**) — creates planned content pieces.
4. **Generate channel versions** — drafts tailored versions for your chosen channels.
5. On any draft channel version, you can also click **Rewrite** (with a custom instruction), **Suggest hashtags and CTAs**, or **Regenerate**.

> **Important:** AI never publishes automatically. Every draft must be reviewed, approved, and scheduled manually.

### Editing Drafts & Managing Creative Assets
- Click **Edit** on any channel version to update **Post text** (live warnings appear if you exceed the channel's character or image limit), **Call to action**, and **Hashtags** (type and press **Enter**), then click **Save**.
- Under **Assets**, click **Upload image** (**JPEG, PNG, WebP, or GIF**, up to **10 MB**, **200–8192 px** per side). Add **Alt text** for accessibility, or **Replace** / **Remove** images.
- On a channel version, click **Assets** → **Choose assets**, select images in display order, and click **Use selected**.

---

## 7. Reviewing, Approving, and Scheduling Posts (Calendar)

### Post Workflow Lifecycle
`Draft` → `In review` → `Approved` → `Scheduled` → `Publishing` → `Published`

1. **Submit for review**: Locks editing/regeneration while waiting for review (click **Withdraw** to return to draft).
2. **Review**: Another administrator opens the post in **Content Studio** or **GlintReach → Calendar → Approvals** tab and clicks **Review**:
   - **Approve**: Locks the version for scheduling.
   - **Request changes**: Requires written **Feedback** and returns the post to `Changes requested`.
3. **Reopen as draft**: Unlocks an approved or scheduled post for edits (requires a fresh approval).

### Scheduling & Viewing the Calendar
1. On an **Approved** post, click **Schedule** (or **Reschedule**), select **Date**, **Time (24-hour)**, explicit **Time zone**, and **Publish to account**, then click **Schedule**.
2. Go to **GlintReach → Calendar** to manage posts across three tabs:
   - **Calendar** tab: Switch between **Month**, **Week**, and **Day** views using **Previous**, **Today**, **Next**, a **Time zone** selector (full IANA list + `UTC`), and status filters (**Scheduled**, **Publishing**, **Published**, **Failed**).
   - **List** tab: Chronological list view with the same time zone and status filters.
   - **Approvals** tab: Queue of posts waiting for administrator review.
3. Click **Cancel schedule** on any pending post to stop it before dispatch.

### Handling Failed or Uncertain Publishes
- **Published**: Shows a **View on provider** link and the **Publishing attempts** history.
- **Failed**: Shows the error reason; resolve it (e.g., reconnect an expired account) and click **Retry publish**.
- **Publishing status uncertain (Ambiguous)**: Triggered if a network timeout occurred after the request was sent. Check your social profile first, then click **I checked — retry publish** only if the post is confirmed not live.

---

## 8. Managing Campaign Enquiries in Your Chatwoot Inbox

GlintReach integrates directly into your existing Chatwoot inbox—there is no separate inbox to monitor.

### How Social Interactions Reach Your Chatwoot Inbox
- **Tracked links → Chatwoot Web Widget / Website enquiries**: Share a GlintReach tracked link in your post. When a visitor clicks it, lands on your website, and starts a Chatwoot Web Widget chat (or submits an enquiry with those tracking parameters), the conversation opens in your normal inbox with attribution attached.
- **Existing Chatwoot social inboxes**: Conversations arriving on Chatwoot's native channels (Facebook Messenger, Instagram, WhatsApp, etc.) are attributed automatically whenever matching referral parameters, UTMs, tracked link tokens, or verified webhook events are present.
- **Direct social comments (Conversation Sync)**: Once your LinkedIn app is approved for the Community Management API (`r_organization_social` / `w_organization_social`) and **Enable conversation sync** is turned on in **Social Accounts**, comments on published posts are pulled directly into the linked Chatwoot inbox (with two-way agent replies when `w_organization_social` is granted).

### Viewing Campaign Context & Filtering Conversations
- **Sidebar panel**: Open any conversation in Chatwoot, open the right-hand sidebar (`Alt+O`), and expand the **Campaign attribution** accordion panel (below **Conversation participants**). When attributed, it shows **Campaign** (with **Open campaign** link), **Objective**, **Channel**, **Source** (`Tracked link`, `Referral parameter`, `UTM parameter`, or `Verified webhook`), **Confidence** (`High` or `Medium`), and **Model** (`First touch`). If no verifiable evidence exists, it displays *"No campaign attribution recorded for this conversation."*
- **Filtering**: In the Chatwoot conversation list, open **Filter conversations** and filter by **Campaign name** to focus on campaign-driven conversations.

### Recording Business Outcomes
Inside an attributed conversation's **Campaign attribution** panel (or in Analytics), any agent or administrator can click **Record outcome**, pick **Qualified lead**, **Booked demo**, or **Conversion**, add optional **Notes**, and click **Save**.

---

## 9. Measuring Results in Analytics

Go to **GlintReach → Analytics**.

### Filtering & Exporting
Use the top toolbar to filter by:
- **From** and **To** dates
- **Time zone** (IANA list + `UTC`)
- **Campaign** (`All campaigns` or a specific campaign)
- **Connected account** (`All accounts` or a specific social profile)

Click **Export CSV** in the top-right corner to download the filtered campaign performance table.

### Three Separated Metric Groups
1. **Social performance**: `Tracked link clicks`, `Published posts`, `Impressions`, `Reactions`
2. **Chatwoot engagement**: `Attributed conversations`, `Inbound enquiries`, `Avg first response`, `Resolution rate`
3. **Business outcomes**: `Total outcomes`, `Qualified leads`, `Booked demos`, `Conversions`

Below the summary cards, review the **Campaign performance** and **Content performance** tables.

### Understanding "Unavailable" vs. "0"
- **Unavailable** means the provider did not return that metric (or no response/resolution timing exists yet). GlintReach never substitutes `0` for missing data.
- **0** means the verified count is genuinely zero.
- **ROI and CPA** are intentionally omitted because ad spend is not tracked in GlintReach.

---

## 10. Troubleshooting and FAQ

### "GlintReach is not enabled"
The `:glint_reach` feature flag is not enabled for your account. Ask your installation administrator to enable it.

### "AI generation is not set up"
An installation administrator needs to add an OpenAI API key in **Super Admin → Captain settings**. All manual planning, drafting, scheduling, publishing, attribution, and analytics features work without AI.

### Why is "Connect LinkedIn" disabled under Social Accounts?
Check the yellow warning banner on the **LinkedIn** card. Either Active Record Encryption keys (`ACTIVE_RECORD_ENCRYPTION_*`) or LinkedIn OAuth credentials (`GLINT_REACH_LINKEDIN_CLIENT_ID` / `SECRET`) have not been configured by your installation administrator yet.

### Why can't I approve a post I submitted?
GlintReach enforces two-person review so no single person can draft and self-approve a live post. Ask another administrator to review it in **Calendar → Approvals**.

### Do LinkedIn comments or direct messages automatically appear in Chatwoot?
For **LinkedIn Organization Pages** with approved Community Management API permissions (`r_organization_social`), yes—turn on **Enable conversation sync** in **GlintReach → Social Accounts** to pull comments directly into a linked Chatwoot inbox (and send two-way replies when `w_organization_social` is granted). For personal LinkedIn profiles (`w_member_social`), LinkedIn does not expose a comment or DM API, so include a GlintReach **Tracked Link** in your post instead.

### Will disabling GlintReach affect normal Chatwoot conversations?
No. All contacts, inboxes, conversations, and messages remain standard Chatwoot records and continue operating normally even if GlintReach is disabled.
