# GlintReach User Manual

**Create once. Reach everywhere.**

GlintReach is your campaign planning, content creation, social publishing, conversation attribution, and analytics workspace built directly into Chatwoot. It lets your team plan campaigns, draft and approve posts, publish to connected social profiles, see which campaigns drive Chatwoot enquiries, and measure real outcomes—all in one place.

---

## Table of Contents

1. [Roles and Permissions](#1-roles-and-permissions)
2. [Navigating GlintReach](#2-navigating-glintreach)
3. [Setting Up Your Brand Profile](#3-setting-up-your-brand-profile)
4. [Connecting Social Accounts](#4-connecting-social-accounts)
5. [Creating Campaigns and Tracked Links](#5-creating-campaigns-and-tracked-links)
6. [Creating Content in Content Studio](#6-creating-content-in-content-studio)
7. [Reviewing, Approving, and Scheduling Posts](#7-reviewing-approving-and-scheduling-posts)
8. [Managing Campaign Enquiries in Your Chatwoot Inbox](#8-managing-campaign-enquiries-in-your-chatwoot-inbox)
9. [Measuring Results in Analytics](#9-measuring-results-in-analytics)
10. [Troubleshooting and FAQ](#10-troubleshooting-and-faq)

---

## 1. Roles and Permissions

GlintReach respects your existing Chatwoot account roles and keeps every account's data strictly isolated:

| Action | Administrator | Agent |
| --- | :---: | :---: |
| View Overview, Brand Profile, Campaigns, Content Studio, Calendar, Analytics | Yes | Yes |
| Edit Brand Profile, Campaigns, Briefs, Assets, and Drafts | Yes | No |
| Use AI Assistant (Strategy, Plan, Channel Versions, Rewrite) | Yes | No |
| Submit for Review / Approve / Request Changes / Schedule / Retry Publish | Yes | No |
| Connect or Disconnect Social Accounts | Yes | No |
| Create or Remove Tracked Links | Yes | No |
| View Campaign Attribution in Chatwoot Conversations | Yes | Yes |
| Record Business Outcomes (Qualified Lead, Booked Demo, Conversion) | Yes | Yes |
| Export Analytics CSV | Yes | Yes |

> **Two-person approval rule:** To prevent accidental posts, the administrator who submits a post for review cannot approve that same submission. Another administrator must review and approve it.

---

## 2. Navigating GlintReach

If GlintReach is enabled for your account, click **GlintReach** in the left Chatwoot navigation sidebar. You will see seven modules:

1. **Overview** — Quick summary and entry point to all modules.
2. **Brand Profile** — Your brand identity, audience, voice, messaging guidelines, prohibited claims, and approved calls to action (CTAs).
3. **Campaigns** — List, search, filter, and create campaigns.
4. **Content Studio** — Edit campaign briefs, generate content with AI, upload images, and craft channel-specific posts.
5. **Calendar** — View scheduled and published posts (Month, Week, Day, or List view) and review pending approvals.
6. **Social Accounts** — Connect social profiles and inspect provider posting limits.
7. **Analytics** — Review verified social metrics, Chatwoot conversation engagement, and recorded business outcomes, or export CSV reports.

---

## 3. Setting Up Your Brand Profile

Before creating campaigns, fill out your **Brand Profile** so every manual or AI-assisted draft matches your voice and follows your compliance rules.

1. Go to **GlintReach → Brand Profile**.
2. Click **Create brand profile** (or **Edit** to update an existing one).
3. Fill in the four sections:
   - **Brand**: Brand name and Website (stored for reference only—GlintReach never crawls external URLs).
   - **About**: Brand description and Products and services.
   - **Audience and market**: Target audience, Geographic market, and Preferred languages.
   - **Voice and messaging**:
     - **Voice and tone** (e.g., *"Friendly, confident, no jargon"*).
     - **Messaging guidelines** (rules every post should follow).
     - **Prohibited claims** (claims that must never appear in content).
     - **Approved calls to action** (type a CTA and press **Enter**).
4. Click **Save**.

---

## 4. Connecting Social Accounts

To publish scheduled posts directly to a social network, an administrator must connect an eligible profile.

### Connecting LinkedIn
1. Go to **GlintReach → Social Accounts**.
2. Review **Supported providers** to see whether setup is **Ready**, along with provider limits (post types, text limit, max images per post, and token lifetime).
3. Click **Connect LinkedIn**.
4. Sign in to LinkedIn and approve all requested permissions.
5. Once redirected back to Chatwoot, your profile appears under **Connected accounts** with status **Connected** and its granted permissions.

### Connection Statuses & Maintenance
- **Connected / Expires in X days**: Ready for publishing. LinkedIn tokens expire after roughly **60 days**—click **Reconnect** before expiry so scheduled posts are not interrupted.
- **Expired — reconnect required**: Token has expired; click **Reconnect** to re-authorize.
- **Missing permissions**: Required posting permissions were not granted during sign-in; click **Reconnect** and approve all requested permissions.
- **Disconnect**: Click **Disconnect** to revoke and remove stored tokens. Scheduled posts targeting that account will not publish until reconnected.

### Enabling Conversation Sync (Direct Comment Pulling)
Each connected social account card displays a **Conversation sync** section:
1. Click **Enable conversation sync** to automatically provision a linked Chatwoot inbox for that account (e.g., `GlintReach · LinkedIn (<Account Name>)`).
2. Status indicators:
   - **Active**: Required API permissions are granted; new post comments sync automatically every 10 minutes (or in real time when webhooks are configured). Click **Sync now** to trigger an immediate pull.
   - **Waiting for API scopes (`r_organization_social`)**: Sync is enabled, and polling will start automatically as soon as your app receives provider approval and you reconnect with those permissions.
   - **Off**: Conversation sync is disabled; click **Disable sync** at any time to pause it.
3. When **write/reply permissions** (e.g., `w_organization_social`) are also granted, outgoing agent replies sent in the linked Chatwoot conversation are posted directly back to the social comment thread.

---

## 5. Creating Campaigns and Tracked Links

Every piece of content belongs to a campaign with a clear brief.

### Creating a Campaign
1. Go to **GlintReach → Campaigns** and click **New campaign**.
2. Fill in the **Campaign brief**:
   - **Campaign name** (e.g., *"Spring collection launch"*).
   - **Objective**: `Awareness`, `Engagement`, `Traffic`, `Leads`, or `Sales`.
   - **Audience**, **Offer**, **Key message**, **Desired action**, **Channels**, optional **Start date** / **End date**, and **Notes**.
3. Click **Create campaign**.
4. You can search campaigns by name or filter by status (`Draft`, `Active`, `Paused`, `Completed`, `Archived`).

> **Note:** Once a campaign is marked **Completed** or **Archived**, its brief is locked and AI generation is turned off to preserve historical accuracy. A campaign must be **Active** for scheduled posts to publish.

### Creating Tracked Links (for Attribution)
Tracked links let you reliably measure which campaigns bring visitors into Chatwoot conversations.

1. Open your campaign and scroll to **Tracked links**.
2. Enter the **Destination URL** (must start with `http://` or `https://`).
3. Optionally customize **UTM source**, **UTM medium**, and **UTM campaign**.
4. Click **Create tracked link**.
5. Click **Copy** to share the generated short tracking link in your posts, emails, or landing pages. Click counts update automatically as visitors use the link.

---

## 6. Creating Content in Content Studio

Go to **GlintReach → Content Studio** and choose a campaign.

### Using the AI Assistant (Optional)
If your installation administrator has configured an AI provider key, the **AI assistant** helps you go from brief to draft without publishing anything automatically:

1. **Save the brief first** — AI always uses the saved brief and Brand Profile.
2. **Generate strategy**: Creates Positioning, Key messages, Content pillars, and Channel approach.
3. **Generate content plan** (or **Add one piece with AI**): Creates planned content items based on the strategy.
4. **Generate channel versions**: Pick one or more channels (e.g., LinkedIn, Facebook, Instagram, X, TikTok) to draft platform-tailored versions.
5. On any individual channel version, you can also:
   - Click **Rewrite** and give a short instruction (e.g., *"Make it shorter and more playful"*).
   - Click **Suggest hashtags and CTAs** and apply suggestions with one click.
   - Click **Regenerate** to create a fresh draft.

> **Important:** AI never publishes automatically. Every draft must be reviewed, approved, and scheduled by a human.

### Editing Drafts Manually
Click **Edit** on any channel version to update:
- **Post text** (live warnings appear if text exceeds the channel's character limit).
- **Call to action**.
- **Hashtags** (type a tag and press **Enter**).

Click **Save** when finished.

### Uploading and Attaching Creative Assets
1. In the **Assets** section of the campaign, click **Upload image**.
   - Supported formats: **JPEG, PNG, WebP, or GIF**.
   - Limits: up to **10 MB**, **200–8192 px** per side.
2. Click **Alt text** on an uploaded image to add an accessibility description.
3. You can **Replace** an image or **Remove** it (removing deletes it from storage and detaches it from all channel versions using it).
4. On any channel version, click **Assets** to open **Choose assets**, select images in the order they should appear, and click **Use selected**.

---

## 7. Reviewing, Approving, and Scheduling Posts

GlintReach uses a structured approval workflow so nothing goes live unreviewed.

### Post Lifecycle
`Draft` → `In review` → `Approved` → `Scheduled` → `Publishing` → `Published`

### Submitting and Reviewing
1. **Submit**: When a draft is ready, click **Submit for review**. (While in review, editing and AI regeneration are locked; click **Withdraw** to return it to draft.)
2. **Review**: Another administrator opens the post—either in **Content Studio** or in **GlintReach → Calendar → Approvals** tab—and clicks **Review**:
   - **Approve**: Locks the approved version so it can be scheduled.
   - **Request changes**: Requires written **Feedback** so the author knows what to revise, and returns the post to `Changes requested`.
3. **Reopen**: If an approved or scheduled post needs edits, click **Reopen as draft**. Editing clears the prior approval and requires a fresh review.

### Scheduling a Post
1. On an **Approved** post, click **Schedule** (or **Reschedule**).
2. Choose the **Date**, **Time (24-hour)**, explicit **Time zone**, and **Publish to account** (your connected social profile).
3. Click **Schedule**.
4. View all upcoming and past posts in **GlintReach → Calendar** using the **Calendar** (Month / Week / Day) or **List** tabs.
5. To stop a pending post before it runs, click **Cancel schedule**.

### Monitoring Publishing & Handling Errors
- **Published**: Displays a **View on provider** link to open the live post, plus an **Attempts** log.
- **Failed**: Shows the error reason and attempt history. Fix the underlying issue (for example, reconnect an expired social account or shorten text) and click **Retry publish**.
- **Publishing status uncertain (Ambiguous)**: If a network timeout occurred after the post was sent to the social network, GlintReach pauses retries to prevent duplicate posts. Check your social profile first—only click **I checked — retry publish** if the post is confirmed not live.

---

## 8. Managing Campaign Enquiries in Your Chatwoot Inbox

GlintReach connects directly to your existing Chatwoot inbox—there is no separate inbox to check.

### How Social Interactions Reach Your Chatwoot Inbox
- **Tracked links → Chatwoot Web Widget / Website enquiries**: Share a GlintReach tracked link in your post. When a visitor clicks it, lands on your website, and starts a chat in your Chatwoot Web Widget (or submits an enquiry carrying those tracking parameters), the conversation appears in your normal Chatwoot inbox with campaign attribution attached.
- **Existing Chatwoot social inboxes**: If your workspace already uses Chatwoot's native channels (such as Facebook Messenger, Instagram, or WhatsApp), those conversations arrive through Chatwoot as usual and are attributed whenever a matching referral parameter, UTM, tracked link token, or verified webhook event is present.
- **Direct social comments (Conversation Sync)**: Once your LinkedIn app is approved for the Community Management API (`r_organization_social` / `w_organization_social`) and you click **Enable conversation sync** on your connected account under **GlintReach → Social Accounts**, GlintReach automatically creates a linked Chatwoot inbox and pulls post comments directly into Chatwoot (with two-way agent replies when `w_organization_social` is granted). Without those approved API scopes, use a GlintReach tracked link in your post.

### Viewing Campaign Context in a Conversation
When an inbound enquiry arrives via a tracked link, referral parameter, UTM parameter, or verified webhook, open the conversation in Chatwoot and look at the **Campaign attribution** card in the right-hand contact/conversation sidebar:

- **Campaign** & **Objective** (with an **Open campaign** link to jump straight to it).
- **Channel** (when linked to a specific published post).
- **Source**: `Tracked link`, `Referral parameter`, `UTM parameter`, or `Verified webhook`.
- **Confidence**: `High` (e.g., tracked link / verified webhook) or `Medium` (e.g., UTM parameter).
- **Model**: `First touch` — each conversation keeps the first verified attribution recorded for it so attribution stays auditable and never silently shifts.

> **No guessing:** If a conversation arrives without verifiable tracking evidence, the panel displays *"No campaign attribution recorded for this conversation."*

### Filtering Attributed Conversations
In your Chatwoot conversation list, use the **Campaign attribution** filter to focus on enquiries driven by GlintReach campaigns without changing your normal inbox workflow.

### Recording Business Outcomes
When a campaign-attributed conversation progresses to a real business milestone, any authorized agent or administrator can record it directly:

1. In the **Campaign attribution** panel (or Analytics view), click **Record outcome**.
2. Choose the **Outcome type**:
   - **Qualified lead**
   - **Booked demo**
   - **Conversion**
3. Optionally add **Notes** and click **Save**.

---

## 9. Measuring Results in Analytics

Go to **GlintReach → Analytics** to evaluate campaign impact across your workspace.

### Filtering Your Report
Use the toolbar at the top to scope the report by:
- **From / To** date range (in your account's timezone).
- **Campaign** (`All campaigns` or a specific campaign).
- **Connected account** (`All accounts` or a specific social profile).

### Three Distinct Metric Groups
GlintReach separates metrics by source so numbers are never mixed or misleading:

1. **Social performance** *(from GlintReach tracking + verified provider APIs)*:
   - Tracked link clicks, Published posts, Impressions, Reach, Reactions, Comments, Shares, Provider clicks.
2. **Chatwoot engagement** *(from real Chatwoot conversation data)*:
   - Attributed conversations, Inbound enquiries, Avg first response time, Resolved conversations, Resolution rate.
3. **Business outcomes** *(from explicitly recorded outcomes)*:
   - Total outcomes, Qualified leads, Booked demos, Conversions.

Below the summary cards, review the **Campaign performance** and **Content performance** breakdown tables.

### Understanding "Unavailable" vs. "0"
- **Unavailable** means the connected social provider did not return that metric (for example, due to API permissions or unsupported fields). GlintReach never substitutes `0` when data is missing.
- **0** means the value is genuinely zero based on verified records.
- **ROI and Cost per Acquisition (CPA)** are intentionally omitted because ad spend data is not tracked in GlintReach.

### Exporting to CSV
Click **Export CSV** to download a spreadsheet of the currently filtered campaign performance metrics.

---

## 10. Troubleshooting and FAQ

### "GlintReach is not enabled"
Your Chatwoot account does not currently have the GlintReach feature enabled. Contact your installation administrator to enable it for your account.

### "AI generation is not set up"
AI features require an OpenAI API key configured by your installation administrator in **Super Admin → Captain settings**. Manual campaign planning, content drafting, scheduling, publishing, attribution, and analytics still work normally without AI.

### Why can't I approve a post I submitted?
GlintReach enforces two-person review for publishing safety. Ask another administrator on your account to review and approve your submission.

### Why didn't my scheduled post publish?
Check the post's **Publishing attempts** error message. Common causes:
- The campaign is not **Active** (e.g., still in `Draft` or `Paused`).
- The connected social account **expired** or was **disconnected** — reconnect it in **Social Accounts**.
- The post text or image count exceeded the provider's limits.

### Why does a social metric show "Unavailable"?
Not every social network API exposes every metric (such as impressions or reach) for all account types or permission levels. GlintReach displays **Unavailable** rather than guessing or showing `0`.

### Do LinkedIn comments or direct messages automatically appear in Chatwoot?
For **LinkedIn Organization Pages** with approved Community Management API permissions (`r_organization_social`), yes—click **Enable conversation sync** on your connected account under **GlintReach → Social Accounts** and comments are pulled directly into a linked Chatwoot inbox with automatic campaign attribution (and two-way replies when `w_organization_social` is granted). For personal LinkedIn profiles (standard `w_member_social` scope), LinkedIn does not expose a comment or DM API, so include a GlintReach **Tracked Link** in your post instead.

### Will disabling GlintReach affect our normal Chatwoot conversations?
No. All contacts, inboxes, conversations, and messages remain standard Chatwoot records and continue working normally even if GlintReach is turned off.
