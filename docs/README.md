# brkmn documentation

brkmn is a shared URL shortener. Signed-in users can create and organize short
links with titles, notes, and tags, inspect privacy-preserving click analytics,
collaborate on and transfer link ownership, import links in bulk, generate PNG
and SVG QR codes, and automate the same workflows through a token-authenticated
JSON API.

## Guides

- [User manual](user-manual.md) is an illustrated step-by-step guide covering
  every website workflow for everyday users and superadmins. Signed-in users
  also read it in the app: **Help** in the header opens it.
- [Application functionality](app-functionality.md) is the concise feature and
  permission reference for the website, redirector, analytics, sharing,
  administration, and API.
- [API documentation](api/README.md) is the starting point for API clients. It
  includes authentication, endpoint, error, rate-limit, token-management, and
  server-configuration guides.
- [OpenAPI specification](api/openapi.yaml) is the machine-readable API v1
  contract.

## Audience

| If you want to... | Start with... |
| --- | --- |
| Learn the website with screenshots | [User manual](user-manual.md) |
| Shorten, tag, filter, or bulk-import links | [Managing links](app-functionality.md#managing-links) |
| Preview a link without counting a click | [Public link preview](app-functionality.md#public-link-preview) |
| Inspect click trends, bot hits, and referrers | [Click analytics](app-functionality.md#click-analytics) |
| Share edit access, transfer ownership, or revert edits | [Sharing, ownership, and edit history](app-functionality.md#sharing-ownership-and-edit-history) |
| Understand what each role can do | [Roles and permissions](app-functionality.md#roles-and-permissions) |
| Manage users, orphaned links, or site rules | [Superadmin settings](app-functionality.md#superadmin-settings) |
| Create or manage an API token | [API tokens](app-functionality.md#api-tokens) |
| Integrate a script or application | [API quick start](api/README.md#quick-start) |
| Give an external user API access | [Tokens for external users](api/external-users.md) |
| Configure the API and defaults in production | [Server configuration](api/configuration.md) |

## Writing the user manual

The help page at `/help` shows `user-manual.md` with the pictures of `images`,
so write it for GitHub and it works in both places. The headings get the same
anchors as on GitHub, and links to other documents of `docs` open them on
GitHub. The app shows no raw HTML from the file. A test checks that every link
of the contents leads to a heading and that every picture exists.
