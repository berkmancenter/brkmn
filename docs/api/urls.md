# URLs

## The URL object

Every endpoint that returns URLs uses this shape:

```json
{
  "id": 123,
  "shortened": "spring-report",
  "short_url": "https://brkmn.example.org/spring-report",
  "preview_url": "https://brkmn.example.org/preview/spring-report",
  "to": "https://example.org/a/very/long/page",
  "title": "Spring Report 2026",
  "note": "Published link for the communications team.",
  "tags": ["reports", "spring-2026"],
  "auto_generated": false,
  "clicks": 57,
  "bot_clicks": 4,
  "last_clicked_at": "2026-12-18T18:45:00.000Z",
  "qr_code_url": "https://brkmn.example.org/api/v1/urls/123/qr",
  "owner": { "id": 42, "email": "you@example.org" },
  "owned_by_you": true,
  "permissions": { "update": true, "destroy": true },
  "last_edited_by": { "id": 42, "email": "you@example.org" },
  "last_edited_at": "2026-11-18T10:02:11.000Z",
  "created_at": "2026-11-18T09:30:00.000Z",
  "updated_at": "2026-11-18T10:02:11.000Z"
}
```

The `owner` and `last_edited_by` fields are included when your account is the owner, an editor, or a superadmin. Both fields are omitted for URLs you can read but not edit.

| Field | Type | Description |
| --- | --- | --- |
| `id` | integer | Use this in `/api/v1/urls/{id}` paths. |
| `shortened` | string | The short code. |
| `short_url` | string | The full short link to share. |
| `preview_url` | string | Public preview page URL where visitors can inspect the destination without counting a click. |
| `to` | string | The destination the short link redirects to. |
| `title` | string or `null` | Optional human-readable label (up to 255 characters). |
| `note` | string or `null` | Optional team context note (up to 2000 characters). |
| `tags` | array of strings | Normalized lowercase tag names attached to the URL. |
| `auto_generated` | boolean | `true` if brkmn picked the short code, `false` if it was chosen. |
| `clicks` | integer | Human click count. |
| `bot_clicks` | integer | Filtered bot and link-preview hit count. |
| `last_clicked_at` | string or `null` | When the link was most recently followed by a human visitor. |
| `qr_code_url` | string | API address of the QR code image. See [Get a QR code](#get-a-qr-code). |
| `owner` | object or `null` | The account that owns the URL. Included only for owners, editors, and superadmins. `null` for orphaned URLs. |
| `owned_by_you` | boolean | Whether the token's account owns the URL. |
| `permissions.update` | boolean | Whether this token can update the URL. |
| `permissions.destroy` | boolean | Whether this token can delete the URL. |
| `last_edited_by` | object or `null` | Who last changed the destination. Included only for owners, editors, and superadmins. |
| `last_edited_at` | string or `null` | When the destination was last changed. |
| `created_at`, `updated_at` | string | Timestamps. |

`permissions` takes both the account's rights and the token's access level into account. For a read-only token, both values are always `false`.

## Who can change a URL

The API uses the same rules as the website:

| | Read & stats | Edit / revisions / revert | Share / transfer / delete |
| --- | --- | --- | --- |
| Owner | Yes | Yes | Yes |
| Editor (collaborator) | Yes | Yes | No |
| Any other account | Yes | No | No |
| Superadmin | Yes | Yes | Yes |

All write operations also require a **Read & write** token. Anything else returns `403`.

## List URLs

```
GET /api/v1/urls
```

Returns URLs, newest first.

| Query parameter | Default | Description |
| --- | --- | --- |
| `scope` | `mine` | `mine`: URLs you own plus URLs shared with you. `all`: every URL on the site. |
| `ownership` | | Narrower view that overrides `scope`: `owned`, `shared`, or `orphaned`. |
| `search` | | Matches short code, destination, title, note, or tags (case-insensitive). |
| `shortened` | | Only the URL with exactly this short code. |
| `tag` | | Only URLs with this tag. |
| `clicks` | | `zero` (unused links) or `positive` (clicked links). |
| `code_type` | | `custom` or `auto`. |
| `page` | `1` | Page number, starting at 1. |
| `per_page` | `25` | URLs per page, from 1 to 100. |

```bash
curl "https://brkmn.example.org/api/v1/urls?tag=events&clicks=positive&per_page=50" \
  -H "Authorization: Bearer $BRKMN_TOKEN"
```

## Get a URL

```
GET /api/v1/urls/{id}
```

Any token can read any URL, as on the website.

## Create a URL

```
POST /api/v1/urls
```

Needs a **Read & write** token. The new URL belongs to the token's account.

| Body field | Required | Description |
| --- | --- | --- |
| `url.to` | Yes | The destination. If it doesn't start with `http://` or `https://`, brkmn adds `https://`. |
| `url.shortened` | No | Custom short code. Leave blank for a random six-letter code. |
| `url.title` | No | Optional human-readable title (up to 255 characters). |
| `url.note` | No | Optional note (up to 2000 characters). |
| `url.tags` | No | Array of tag strings (e.g. `["events", "spring-2026"]`) or a comma-separated string (up to 20 tags). |

You can also send the fields without the `url` wrapper, for example `{"to": "https://example.org", "tags": ["events"]}`.

```bash
curl https://brkmn.example.org/api/v1/urls \
  -H "Authorization: Bearer $BRKMN_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"url": {"to": "https://example.org/page", "shortened": "spring-report", "title": "Spring Report", "tags": ["reports", "spring-2026"]}}'
```

Destinations must be valid `http://` or `https://` URLs (max 10 KB) and are checked against `localhost`, the site's short domain, and any domain blocklist/allowlist configured in **Settings → Site settings**. Short codes are checked against existing links (case-insensitively when enabled in Site settings), configured reserved shortcodes, application routes, and public files.

## Bulk create URLs

```
POST /api/v1/urls/bulk
```

Needs a **Read & write** token. Creates up to 200 URLs in one request. Each item is validated independently so valid entries still succeed.

```bash
curl https://brkmn.example.org/api/v1/urls/bulk \
  -H "Authorization: Bearer $BRKMN_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"urls": [{"to": "https://example.org/a", "shortened": "talk-a", "tags": ["conf"]}, {"to": "https://example.org/b"}]}'
```

Response (`200 OK`):

```json
{
  "results": [
    { "row": 1, "status": "created", "url": { "id": 124, "shortened": "talk-a", "...": "..." } },
    { "row": 2, "status": "created", "url": { "id": 125, "shortened": "QWERTY", "...": "..." } }
  ],
  "meta": { "total": 2, "created": 2, "failed": 0 }
}
```

Invalid rows have `"status": "error"` and an `"errors"` object listing messages by field.

## Update a URL

```
PATCH /api/v1/urls/{id}
```

Updates destination (`to`), `title`, `note`, or `tags`. Needs a **Read & write** token and edit permission (owner, editor, or superadmin). Short codes cannot be changed (`422`). Changing `to` records `last_edited_by`, `last_edited_at`, and a new entry in destination edit history.

## Delete a URL

```
DELETE /api/v1/urls/{id}
```

Deletes the URL immediately (`204 No Content`). Needs a **Read & write** token and owner or superadmin permission.

## Get a QR code

```
GET /api/v1/urls/{id}/qr
```

Returns a QR code for the URL's `short_url`. Any token can use it.

| Query parameter | Default | Description |
| --- | --- | --- |
| `format` | `png` | `png` (`image/png`) or `svg` (`image/svg+xml`). You can also send `Accept: image/svg+xml`. |
| `size` | `400` | PNG pixel dimensions (`100`–`2000`). Ignored for SVG. |

```bash
# High-res PNG
curl "https://brkmn.example.org/api/v1/urls/123/qr?size=1200" \
  -H "Authorization: Bearer $BRKMN_TOKEN" \
  -o spring-report-1200.png

# Vector SVG for print
curl "https://brkmn.example.org/api/v1/urls/123/qr?format=svg" \
  -H "Authorization: Bearer $BRKMN_TOKEN" \
  -o spring-report.svg
```

## Get click analytics

```
GET /api/v1/urls/{id}/stats
```

Returns privacy-preserving daily click counts, bot/preview totals, `last_clicked_at`, and top coarse referrer domains.

| Query parameter | Default | Description |
| --- | --- | --- |
| `days` | `30` | Number of recent days to return in `daily_clicks` (`1`–`365`). |

```bash
curl "https://brkmn.example.org/api/v1/urls/123/stats?days=14" \
  -H "Authorization: Bearer $BRKMN_TOKEN"
```

```json
{
  "stats": {
    "url_id": 123,
    "shortened": "spring-report",
    "clicks": 57,
    "bot_clicks": 4,
    "last_clicked_at": "2026-12-18T18:45:00.000Z",
    "days": 14,
    "daily_clicks": [
      { "date": "2026-12-05", "clicks": 3, "bot_clicks": 0 }
    ],
    "referrers": [
      { "domain": "direct", "clicks": 31 },
      { "domain": "linkedin.com", "clicks": 16 }
    ]
  }
}
```

## Collaborators

Manage who has edit access to a link.

### List owner and collaborators

```
GET /api/v1/urls/{url_id}/collaborators
```

Available to the owner, editors, and superadmins.

```json
{
  "owner": { "id": 42, "email": "owner@example.org" },
  "collaborators": [
    {
      "id": 9,
      "user": { "id": 43, "email": "editor@example.org" },
      "granted_by": { "id": 42, "email": "owner@example.org" },
      "created_at": "2026-12-10T14:22:00.000Z"
    }
  ]
}
```

### Grant edit access

```
POST /api/v1/urls/{url_id}/collaborators
```

Needs a **Read & write** token and owner or superadmin permission.

```bash
curl -X POST https://brkmn.example.org/api/v1/urls/123/collaborators \
  -H "Authorization: Bearer $BRKMN_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"email": "editor@example.org"}'
```

Returns `201 Created` (or `200 OK` if the user already has edit access).

### Remove edit access

```
DELETE /api/v1/urls/{url_id}/collaborators/{id}
```

Needs a **Read & write** token and owner or superadmin permission. Use the collaborator record `id` returned by `GET /collaborators`. Returns `204 No Content`.

## Transfer ownership

```
PATCH /api/v1/urls/{url_id}/ownership
```

Transfers link ownership to another existing user (or assigns an owner to an orphaned link). Needs a **Read & write** token and owner or superadmin permission.

| Body field | Required | Description |
| --- | --- | --- |
| `email` | Yes | Email address of the new owner. |
| `keep_previous_owner_as_editor` | No | Defaults to `true`. Keeps the previous owner as an editor. |

```bash
curl -X PATCH https://brkmn.example.org/api/v1/urls/123/ownership \
  -H "Authorization: Bearer $BRKMN_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"email": "new-owner@example.org", "keep_previous_owner_as_editor": true}'
```

Returns `200 OK` with `{ "url": { ... } }`.

## Destination edit history & revert

### List revisions

```
GET /api/v1/urls/{url_id}/revisions
```

Available to the owner, editors, and superadmins. Returns up to 50 recent destination changes, newest first.

```json
{
  "revisions": [
    {
      "id": 15,
      "previous_to": "https://example.org/v1",
      "new_to": "https://example.org/v2",
      "edited_by": { "id": 43, "email": "editor@example.org" },
      "created_at": "2026-12-15T11:30:00.000Z"
    }
  ]
}
```

### Restore a previous destination

```
POST /api/v1/urls/{url_id}/revisions/{id}/revert
```

Needs a **Read & write** token and edit permission. Restores the link's destination to that revision's `previous_to` URL, records the restore as a new revision, and returns `200 OK` with `{ "url": { ... } }`.
