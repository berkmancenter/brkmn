# brkmn User Manual

This guide walks through everyday link management, collaboration, analytics, bulk imports, API tokens, and superadmin controls in **brkmn**.

The menu at the top of every page has **Search**, the theme switch (**Classic** / **Light**), **Tools** (bulk import), **Settings** (API tokens and, for superadmins, administration), **Help** (this manual), your account, and **Sign out**. On narrow screens these items are behind the **Menu** button.

## Contents

1. [Getting started & creating links](#1-getting-started--creating-links)
2. [Browsing, searching, and filtering links](#2-browsing-searching-and-filtering-links)
3. [Editing destinations & metadata](#3-editing-destinations--metadata)
4. [QR codes (PNG, SVG & clipboard copy)](#4-qr-codes-png-svg--clipboard-copy)
5. [Sharing, access requests, ownership transfer & edit history](#5-sharing-access-requests-ownership-transfer--edit-history)
6. [Click analytics, bot filtering & top referrers](#6-click-analytics-bot-filtering--top-referrers)
7. [Bulk CSV import](#7-bulk-csv-import)
8. [Redirect page & public link preview](#8-redirect-page--public-link-preview)
9. [Personal API tokens](#9-personal-api-tokens)
10. [Superadmin: Users & orphaned links](#10-superadmin-users--orphaned-links)
11. [Superadmin: Site settings](#11-superadmin-site-settings)

---

## 1. Getting started & creating links

Sign in to brkmn to open the main dashboard. The **Shorten a URL** box sits at the top of the page:

1. Paste any HTTP or HTTPS destination into **URL to shorten** (if you omit `https://`, brkmn adds it automatically).
2. Optionally expand **Optional short code, title, note & tags** (folded away by default):
   * Type a custom **Short code**. As you type, brkmn checks availability live and tells you whether the code is **Available**, already taken, reserved by the site, or contains unsupported characters. Leave it blank to generate a random six-letter code.
   * Give the link a human-readable **Title**, comma-separated **Tags** (for example `fellowships, spring-2026`), and a team context **Note**.
3. Click **Shorten**. The new link is added immediately to **My URLs**. If a validation error occurs, brkmn keeps what you typed so you can fix it without re-entering the form.

![Shorten a URL form with the optional short code (live check), title, note, and tags expanded](images/01-dashboard-and-create.png)

> **Tip:** Drag **Shorten on &lt;host&gt;** (on the right, above the form) to your browser's bookmarks bar to shorten the current web page in one click.

---

## 2. Browsing, searching, and filtering links

Below the creation form, links are grouped into two independently paginated lists:

* **My URLs** — links you own and links shared with you as an editor.
* **All URLs** — every other link in the installation.

The number next to each list's heading is how many links it has on all its pages, with the current search and filters. The Users, Orphaned links, and API token lists in **Settings** show their count the same way.

Use the **Search** button in the top menu to search across short codes, destinations, titles, notes, and tag names. Use the **filter toolbar** directly above the lists to narrow by:

* **Show**: *All lists*, *Owned by me*, *Shared with me*, or *Orphaned (no owner)*.
* **Clicks**: *Any clicks*, *0 clicks (unused)*, or *Has clicks*.
* **Code**: *Any code*, *Custom*, or *Auto-generated*.
* **Tag**: any tag currently used in the installation. You can also click any tag pill right inside the table to filter by that tag.

Each row shows:

* The short code (plain text, so looking at the list never counts as a click; long custom codes truncate with an expand button, and hovering shows the whole short link), copy-to-clipboard icon, QR code icon, Edit icon, Sharing & Details icon (showing a red badge when edit access requests are waiting for your review), and the **More actions** (…) menu.
* The full destination URL, optional title, note excerpt, and clickable tag pills.
* Creation timestamp, human click count, and when the link was most recently clicked.

![Filter bar and My URLs table showing titles, notes, tags, pending request badges, and click activity](images/02-list-filters-and-table.png)

---

## 3. Editing destinations & metadata

Owners, editors, and superadmins can click the **Edit** (pencil) icon on any eligible link to open the inline edit dialog without losing their page or scroll position:

* Update **Full URL** to repoint the short link while keeping the short code intact (links already printed or published keep working).
* Add or update **Title**, **Note**, and **Tags**.
* Click **Save** to update the row immediately. Every destination change is automatically recorded in the link's edit history.

![Edit dialog showing Full URL, Title, Note, Tags, and last-edit metadata](images/03-edit-dialog.png)

---

## 4. QR codes (PNG, SVG & clipboard copy)

Click the **QR** icon on any link row to open the QR code dialog:

* Preview a crisp vector QR code immediately.
* Choose a **PNG size** (`200 × 200 px`, `400 × 400 px`, `800 × 800 px`, or `1200 × 1200 px`).
* Click **Download PNG** to save a raster image at the chosen size.
* Click **Download SVG** for an infinitely scalable vector file ideal for print posters, postcards, and presentation slides.
* Click **Copy PNG image** to place the QR image directly onto your clipboard for pasting into documents or slides, or **Open PNG** to view it in a new tab.

![QR code dialog with SVG preview, PNG size selector, download, and copy buttons](images/04-qr-dialog.png)

---

## 5. Sharing, access requests, ownership transfer & edit history

Click the **Share edit access** icon on any link to open its sharing dialog. The **More actions** (…) icon next to it opens a menu with **Statistics**, **History** (owners, editors, and superadmins), **Transfer ownership** (owners and superadmins), and **Delete** (owners and superadmins).

### Delegating edit access & answering requests

* **Share edit access**: Owners and superadmins enter an existing user's email address and click **Share**. The link appears in that user's **My URLs**, and they receive an email notification.
* **Request edit access**: Signed-in users who cannot edit a link see a **Request edit access** button at the bottom of the dialog. Owners receive an email and see a badge on the link's share icon, where they can **Approve** or **Deny** the request.
* **Remove access**: Click the trash icon next to an editor to revoke edit permission.

![Sharing dialog with the share form and people with access](images/05-details-sharing-and-history.png)

### Transferring ownership

* Choose **More actions → Transfer ownership**. The dialog shows the current owner.
* Enter another user's email address and click **Transfer**, or click **Make owner** next to one of the link's editors.
* Keep **Keep current owner as editor** checked (the default) if you still want edit access after transferring ownership.
* For orphaned links with no owner, superadmins see **Assign owner** in the menu instead.

### Destination history & one-click revert

* Choose **More actions → History** to see who edited the destination last and the **Destination history**: every change with the previous URL, new URL, editor, and timestamp.
* Click **Restore previous** on any entry to revert the destination in one click. The restore itself is recorded as a new entry so history is never lost.

---

## 6. Click analytics, bot filtering & top referrers

Choose **More actions → Statistics** on any link to inspect privacy-preserving click analytics (brkmn never stores visitor IP addresses or personal tracking cookies):

* **Summary cards**: Total human clicks, Last 7 days, Last 30 days, and filtered Bot / preview hits.
* **Last clicked**: Relative and exact timestamp of the most recent human click.
* **Daily clicks (last 30 days)**: Hover over any bar to inspect the exact date, human click count, and bot hit count.
* **Top referrers**: Coarse hostname-only breakdown (such as `direct`, `newsletter.example.org`, `linkedin.com`, or `mastodon.social`) with counts and percentages. Full referring paths and query parameters are never stored. At most 50 hosts are kept for each link, clicks from further new hosts are counted as `other`.

![Click statistics dialog with the 30-day bar chart and top referrers](images/06-details-analytics.png)

---

## 7. Bulk CSV import

Need to create dozens of links for a conference program, syllabus, or campaign? Click **Tools** in the top menu. Tools has tabs like **Settings**; **Bulk import** is the first one (and for now the only tool):

1. Download the **sample CSV template** if you want a starting file, or paste lines directly into the text area.
2. Supported CSV headers are `to,shortened,title,note,tags` (you can also paste plain URLs, one per line, and leave `shortened` blank to auto-generate codes). Up to 200 URLs can be imported per batch.
3. Click **Import URLs**. Valid rows are created immediately while any invalid rows are flagged clearly in the per-row results table without cancelling the rest of the batch.

![Tools page with the Bulk import tab showing pasted CSV input and per-row created and error results](images/07-bulk-import.png)

---

## 8. Redirect page & public link preview

By default a short link redirects at once. A superadmin can turn on a redirect page by setting a countdown in **Site settings**. Then opening a short link in a browser first shows where it leads: the destination domain, the full URL, and the title. After the countdown the browser goes on to the destination by itself; **Go now** goes there right away. The visit counts as a click when the page opens. Back in the browser returns to the page before the short link, not to the countdown.

Bots and chat link-preview unfurlers (so Slack, LinkedIn, and others still show the destination's own preview), `HEAD` checks, and scripts that don't ask for an HTML page (like `curl`) are always redirected at once.

![Redirect page with a countdown ring, the destination domain, a Go now button, and the link details](images/08-redirect-page.png)

Anyone—even without a brkmn account—can also inspect where a short link leads before following it, **without counting as a click** and without a countdown:

* Append a `+` to any short URL (for example `https://brk.mn/spring-symposium+`), or
* Visit `/preview/<short-code>` (for example `https://brk.mn/preview/spring-symposium`).

The preview page highlights the **Destination domain**, shows the full URL and any title, and offers a **Continue to destination** button. The note and tags are shown only to signed-in users. Owner emails and click counts are never shown on preview pages.

![Public link preview page showing destination domain, full URL, note, tags, and continue button](images/08-link-preview.png)

---

## 9. Personal API tokens

Open **Settings → API tokens** to integrate scripts, newsletters, or other tools with the brkmn JSON API (`/api/v1`):

* Choose a descriptive **Name**, an access level (**Read-only** or **Read & write**), and an expiration period (7, 30, 90, 180, or 365 days, or never).
* Copy the generated `brkmn_...` secret immediately—it is shown only once.
* Use **Regenerate** to rotate a token secret or **Revoke** to disable it permanently.

See the [API documentation](api/README.md) for endpoint examples and the [OpenAPI specification](api/openapi.yaml).

![Settings API tokens page for creating and managing personal API tokens](images/09-api-tokens.png)

---

## 10. Superadmin: Users & orphaned links

Superadmins see additional management tabs under **Settings**. Open **Settings → Users** to oversee accounts across the installation:

* Search users by email or username and filter by **Account type** (*Superadmins*, *Regular users*, *External API-only*) or **Status** (*Locked*, *Unconfirmed*).
* Inspect each user's owned link count and active API token count.
* **Unlock** locked database accounts in one click.
* **Make superadmin** or **Remove superadmin** (brkmn prevents removing your own superadmin role, leaving zero superadmins, or granting superadmin to an external API-only account).
* Expand **Reassign links** on any user row to bulk-transfer all of a departing colleague's links to a new owner.

![Superadmin Users tab showing account badges, link and token counts, and actions](images/10-admin-users.png)

Scroll down to the **Orphaned links** section to view every link that has no owner (such as legacy links or links whose owner account was deleted). Select specific links—or leave all boxes unchecked to transfer all orphaned links—enter a target email, and click **Assign orphaned links**.

![Orphaned links section in the Superadmin Users tab with bulk reassignment controls](images/11-admin-orphaned-links.png)

---

## 11. Superadmin: Site settings

Open **Settings → Site settings** to configure installation-wide validation and redirector rules without restarting the server:

* **Reserved shortcodes**: Short codes users cannot claim (defaults include `sidekiq`, `settings`, `preview`, `.`, `..`; application routes, files in `public/`, `sidekiq`, `settings`, `.` and `..` are always protected, also when removed from the list).
* **Blocked destination domains**: Optional blocklist of destination domains. Blocking `example.org` also blocks subdomains such as `sub.example.org`. `localhost` and your brkmn host remain blocked at all times. Write internationalized domains in their ASCII form (`xn--...`).
* **Allowed destination domains (optional allowlist)**: Leave blank to allow any non-blocked HTTP/HTTPS destination, or list allowed domains/subdomains to restrict shortening to approved hosts.
* **Case-insensitive shortcode matching**: Enabled by default, so `/Spring` and `/spring` resolve to the same link, and new custom codes cannot differ only by letter case. Links that already differ only by letter case keep working: an exact match is always checked first.
* **Redirect countdown (seconds)**: How long the redirect page shows where a short link leads before it opens the destination (`0`–`60`). The default `0` redirects at once, without the page.
* **Filter bot & link-preview hits from click counts**: Enabled by default so search crawlers, HEAD probes, and social/chat preview unfurlers (Slack, Twitter/X, LinkedIn, Discord, WhatsApp, etc.) are counted separately as bot hits instead of inflating human click counts.
* **Footer text**: The line at the bottom of every page. Leave it blank to hide the footer.
* **Show the logo next to the site name**: Enabled by default. Turn it off to show only the site name in the header and on the log-in page.

![Superadmin Site settings tab with reserved shortcodes, domain rules, and redirector toggles](images/12-admin-site-settings.png)
