# Application functionality

brkmn turns long HTTP or HTTPS destinations into short, shareable links. It is
also a shared directory of links: authenticated users can organize links with
titles, notes, and tags, inspect privacy-preserving click analytics, collaborate
on destinations with revision history, transfer ownership, and manage everything
from the website or the JSON API.

For an illustrated walkthrough of every screen, see the
[User manual](user-manual.md).

## Roles and permissions

The website distinguishes visitors, signed-in users, editors, link owners, and
superadmins.

| Capability | Visitor | Signed-in user | Editor | Owner | Superadmin |
| --- | --- | --- | --- | --- | --- |
| Follow or preview a short link | Yes | Yes | Yes | Yes | Yes |
| Browse destinations, metadata, and click stats | No | Yes | Yes | Yes | Yes |
| Create links (single or bulk CSV) | No | Yes | Yes | Yes | Yes |
| Open, download (PNG/SVG), or copy QR codes | No | Yes | Yes | Yes | Yes |
| Request edit access | No | Yes | Already has access | Already has access | Already has access |
| Edit destination, title, note, and tags | No | No | Yes | Yes | Yes |
| View edit history and restore previous destination | No | No | Yes | Yes | Yes |
| Delete the link | No | No | No | Yes | Yes |
| Share or remove edit access | No | No | No | Yes | Yes |
| Transfer ownership | No | No | No | Yes | Yes |
| Resolve access requests | No | No | No | Yes | Yes |
| Manage every API token, user, orphan, and site setting | No | No | No | No | Yes |

An **editor** is a user to whom the owner has granted edit access. Editing does
not transfer ownership and does not grant permission to delete, reshare, or
transfer the link. A superadmin can manage links belonging to any user,
including orphaned links with no owner.

## Following short links

A short link is public and does not require an account. Visiting
`https://<brkmn-host>/<short-code>` records the hit atomically and leads to its
saved destination:

- By default every visitor is redirected at once (`302`).
- With a countdown set, browsers get a redirect page first: one box in the
  middle of the screen, without the header bar. It shows the destination
  domain, the full destination URL, and the title (the note and tags only to
  signed-in users), counts down, and then opens the destination. **Go now**
  opens it right away. The page replaces itself in the browser history, so
  Back returns to the page before the short link. Without JavaScript a
  `<meta refresh>` opens the destination after the same time.
- The countdown is the **Redirect countdown (seconds)** site setting (`0`–`60`).
  The default `0` leaves the page off and redirects at once.
- `HEAD` requests, known crawlers and link-preview unfurlers, and clients that
  don't ask for `text/html` (`curl`, scripts, link checkers) always get an
  immediate `302` redirect, so chat apps still unfurl the destination itself.

- When **case-insensitive shortcode matching** is enabled in Site settings
  (default), exact matches are checked first and case-insensitive matches
  resolve to the same link.
- When **bot & link-preview filtering** is enabled (default), `HEAD` requests
  and known crawlers/link-preview unfurlers (such as Slackbot, Twitterbot,
  LinkedInBot, Discordbot, WhatsApp, Googlebot, etc.) increment `bot_clicks`
  separately instead of human `clicks`.
- Human clicks atomically increment total `clicks`, update `last_clicked_at`,
  record an aggregated daily count, and record the coarse referring hostname
  (or `direct`), without storing visitor IPs, paths, or query parameters.

An unknown code returns a not-found page instead of redirecting. Deleting a
link makes its old short URL return that page immediately.

### Public link preview

Visitors can inspect where a short link leads without a countdown, a redirect,
or counting a click by visiting either:

- `https://<brkmn-host>/<short-code>+`, or
- `https://<brkmn-host>/preview/<short-code>`.

The preview page displays the short link, highlighted destination domain, full
destination URL, optional title, creation date, and a **Continue to
destination** button. The note and tags are shown only to signed-in users.
Owner emails and click statistics are never shown on preview pages.

## Managing links

The main page is available to authenticated users and provides a quick-creation
form, a filter toolbar, and two independently paginated lists:

- **My URLs** contains links the current user owns and links shared with them
  as an editor.
- **All URLs** contains the other links in the installation.

Each list heading shows how many links the list has on all its pages, with the
current search and filters applied; adding a link updates the **My URLs**
count without reloading. The Settings lists (Users, Orphaned links, API tokens,
All API tokens) show their counts the same way.

Each row displays the short code, destination URL, optional title, note excerpt,
clickable tag pills, creation time, click total, and last-clicked time. Row
actions let eligible users copy the short URL, open the QR code modal, edit
the link, and open the sharing dialog (with a count badge on the icon whenever
pending edit-access requests await review). The **More actions** (…) menu opens
click statistics, edit history, and ownership transfer, each in its own dialog,
and holds **Delete**.

### Create a link

Enter a destination and, optionally, a custom short code, title, note, and
comma-separated tags. The optional fields are folded away under **Optional
short code, title, note & tags**; they open by themselves when the form comes
back with one of them filled in or with an error in one of them.

- A destination must be an HTTP or HTTPS URL with a host and may be up to 10 KB.
- If the scheme is omitted, brkmn adds `https://`.
- Surrounding spaces and duplicate leading HTTP/HTTPS schemes are normalized.
- Destinations pointing to `localhost`, the configured brkmn short domain, any
  domain on the admin **blocked domains** list, or any domain outside an
  optional admin **allowed domains** list are rejected.
- A blank short code produces a random six-letter uppercase code.
- A custom code may use letters, digits, `-`, `_`, `.`, and `*`, and cannot
  conflict with an existing code, configured reserved shortcodes, application
  routes, or public files. `sidekiq`, `settings`, `.` and `..` are always
  reserved.
- Typing in the custom code field checks availability live (`GET /urls/check_shortcode`).
- Submitting via Turbo preserves form inputs on validation errors and inserts
  newly created links into **My URLs** without a full reload.

The user who creates the link becomes its owner.

### Bulk CSV import

From **Tools → Bulk import** in the header (`/urls/bulk`), users can create up to 200
short links in one batch by uploading a CSV file or pasting URLs/CSV text.
**Tools** groups such helpers in tabs like **Settings**; bulk import is the only
tool for now:

- Supported header columns: `to` (or `url`/`destination`), `shortened` (or
  `code`), `title`, `note`, and `tags`. Plain headerless lines (one URL per
  line, or positional CSV) are also supported.
- A downloadable sample CSV template is available at `/urls/bulk_template`.
- Each row is validated independently so valid rows succeed while any invalid
  rows are reported in the per-row results table.

### Search, filter, sort, and paginate

- **Search** matches short codes, destinations, titles, notes, and tag names
  case-insensitively and treats `%` and `_` as literal characters.
- **Filters** narrow both lists by ownership (*All lists*, *Owned by me*,
  *Shared with me*, *Orphaned*), click activity (*0 clicks*, *Has clicks*), code
  type (*Custom*, *Auto-generated*), and tag (dropdown or clicking a tag pill).
- Both lists share the selected sort column and direction (`shortened`, `to`,
  `created_at`, `clicks`, or `last_clicked_at`), keep independent page numbers,
  and preserve filters, sort, and scroll position across edits and deletes.

### Edit a link

Owners, editors, and superadmins can change a link's destination, title, note,
and tags. The short code stays fixed so previously shared links continue to
work. The website opens the edit form in a dialog when JavaScript is available
and falls back to `/urls/:id/edit` without JavaScript.

### Delete a link

Only the owner or a superadmin can delete a link, from the row's **More
actions** menu. Deletion asks for confirmation and removes its collaborators, access requests, tags, revisions,
and click analytics records.

### Copy and QR code dialog

- The copy action copies the full short URL to the clipboard and confirms it
  with a short message at the bottom of the screen.
- Clicking the QR icon opens a modal dialog with a crisp inline **SVG** preview,
  a **PNG size selector** (`200`, `400`, `800`, or `1200` px), **Download PNG**,
  **Download SVG**, **Copy PNG image** (using the Clipboard API), and **Open PNG**
  in a new tab. Without JavaScript, the link returns a 400 × 400 PNG directly.

### Bookmarklet

The **Shorten on &lt;host&gt;** link on the right above the creation
form can be dragged to the browser's bookmarks toolbar. Running it from another page opens brkmn with that page's
URL pre-filled in the creation form.

## Click analytics

In the **Statistics** dialog from a row's **More actions** menu (available to
any signed-in user), brkmn shows privacy-preserving click analytics with zero
IP storage or tracking cookies:

- **Total human clicks**, **Last 7 days**, **Last 30 days**, and **Bot / preview hits**.
- **Last clicked** timestamp.
- A **30-day daily clicks bar chart** (inline SVG with per-day tooltips).
- **Top referrers** broken down by coarse normalized hostname (`direct`,
  `linkedin.com`, `newsletter.example.org`, etc.) with counts and percentages.
  At most 50 hosts are kept for each link, clicks from further new hosts are
  counted as `other`.

## Sharing, ownership, and edit history

The sharing dialog grants and removes edit access and answers access requests.
Ownership transfer and edit history open from the row's **More actions** menu.

### Grant and remove edit access

- Owners and superadmins can grant edit access to any existing user by email.
  The link appears in the editor's **My URLs**, an email notification is sent,
  and any pending request from that user is automatically approved.
- Removing an editor revokes edit access immediately, emails the user, and
  denies any pending request from that user.

### Request edit access

- Signed-in users who cannot edit a link can request access from its sharing
  dialog. The owner receives an email and sees a count badge on the link row's
  share icon.
- Approving grants edit access and notifies the requester; denying notifies the
  requester and enforces a 24-hour cooldown before asking again.

### Ownership transfer & orphan reassignment

- Owners and superadmins can transfer a link's ownership to another user in
  the **Transfer ownership** dialog, by email or by clicking **Make owner** next
  to one of the link's editors (with an option, checked by default, to keep
  the previous owner as an editor). The new owner receives an email
  notification.
- For orphaned links (where `user_id` is blank), superadmins can assign an
  owner from the row's **More actions → Assign owner** or bulk-reassign them
  from **Settings → Users**.

### Destination edit history & revert

- Every time a link's destination changes (via the website, revert, or API),
  brkmn records `last_edited_by` / `last_edited_at` and appends a revision
  entry (`previous_to → new_to`, editor, timestamp).
- Owners, editors, and superadmins see the last edit and **Destination
  history** in the **History** dialog and can click **Restore previous** to
  revert to an earlier destination in one click (recording the restore as a
  new revision).

## Accounts and sign-in

An installation selects one website authentication mode with `DEVISE_AUTH_TYPE`:

| Mode | Behavior |
| --- | --- |
| `db` | Email/password registration, email confirmation, password reset, remember-me, and email unlock workflows. |
| `cas` | CAS single sign-on; users are created when they first authenticate. Signing out also signs out from CAS. |
| `saml` | SAML single sign-on; user attributes are mapped from the assertion and access can optionally require group membership. |
| `headers` | A trusted authenticating proxy supplies `X-Auth-Email` and `X-Auth-Name` on every website request. No website sign-out link is shown. |

In database mode, passwords must contain at least 12 characters. An account is
locked after 10 failed attempts and can be unlocked by email, automatically
after one hour, or manually by a superadmin in **Settings → Users**.
Authentication form submissions are rate-limited to 10 attempts in three minutes.

API-only accounts created for external integrations cannot sign in to the
website or request a password reset. If the same person later authenticates
through CAS, SAML, or a trusted header proxy, the account becomes a regular
website account without invalidating its API tokens.

## API tokens

Every signed-in user can open **Settings → API tokens** and create personal
tokens (**Read-only** or **Read & write**, expiring after 7–365 days or never).
Plaintext values are shown once; brkmn stores only a SHA-256 digest.

## Superadmin settings

Superadmins have four administrative tabs under **Settings**:

- **All tokens**: Lists every API token across users with search and status/type
  filters; allows revoking any token or reissuing external claim links.
- **External users**: Creates an API-only account and emails a single-use
  72-hour token claim link.
- **Users** (`/settings/admin/users`): Lists all accounts with search and
  filters (*Superadmins*, *Regular users*, *External API-only*, *Locked*,
  *Unconfirmed*), link and active token counts, one-click **Unlock** for locked
  accounts, **Make/Remove superadmin** (with guards against self-demotion,
  removing the last superadmin, or promoting API-only accounts), per-user bulk
  link reassignment, and an **Orphaned links** section to view and bulk-assign
  ownerless links.
- **Site settings** (`/settings/admin/site_settings`): Configures reserved
  shortcodes, optional destination domain blocklist and allowlist,
  case-insensitive shortcode matching, bot/link-preview click filtering, the
  redirect countdown in seconds (`0`, the default, redirects at once), the
  footer text (blank hides the footer), and whether the logo is shown next to
  the site name.

## JSON API

The versioned JSON API under `/api/v1` supports:

- checking the account and token (`GET /api/v1/me`);
- listing, searching, and filtering links (including `ownership`, `tag`, `clicks`, and `code_type`);
- reading, creating (with metadata/tags), bulk-importing (`POST /api/v1/urls/bulk`), updating, and deleting links;
- downloading QR codes as PNG (configurable `size`) or SVG (`format=svg`);
- reading aggregated click analytics (`GET /api/v1/urls/{id}/stats`);
- managing collaborators (`GET/POST/DELETE /api/v1/urls/{url_id}/collaborators`);
- transferring ownership (`PATCH /api/v1/urls/{url_id}/ownership`); and
- inspecting and reverting destination history (`GET /api/v1/urls/{url_id}/revisions`, `POST .../revert`).

Start with the [API quick start](api/README.md#quick-start), or use the
[OpenAPI specification](api/openapi.yaml).

## Interface preferences and operational endpoints

- Users can switch between the light and classic themes (saved in a cookie for
  one year). Classic draws the page on black over a dark red background, with
  warm grey boxes, table headers and tags (tags with red text).
- Header items: **Search**, theme switch, **Tools** (bulk import), **Settings**,
  **Help**, the signed-in account, and **Sign out**.
- **Help** (`/help`) opens the [user manual](user-manual.md) in the app, with
  its pictures. Links to the other documents, such as the API documentation,
  open them on GitHub.
- **Search** opens the search form below the header; <kbd>Esc</kbd> closes it.
- On screens narrower than 1280 pixels the header shows the site name,
  **Search**, and a **Menu** button holding the signed-in email, theme switch,
  **Tools**, **Settings**, **Help**, and **Sign out**.
- `GET /up` is a health endpoint for load balancers and uptime monitors.
- When Sidekiq's web interface is enabled, it is mounted at `/sidekiq`; access
  should be restricted by the deployment.
