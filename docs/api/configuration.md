# Server configuration

## Upgrading

The API adds two database migrations: an `api_tokens` table, and an `api_only` column on `users`. Run them when you deploy:

```bash
bin/rails db:migrate
```

It also adds the `rack-cors` gem, so run `bundle install` (or rebuild your Docker image).

## Environment variables

| Variable | Default | Description |
| --- | --- | --- |
| `API_RATE_LIMIT` | `300` | Requests each token may make per window |
| `API_RATE_LIMIT_PERIOD` | `300` | Window length in seconds |
| `API_CORS_ORIGINS` | `*` | Comma-separated list of websites allowed to call the API from browser JavaScript, such as `https://tools.example.org,https://intranet.example.org`. `*` allows any site. Set it to an empty value to turn CORS off. |
| `HOST` | `example.com` | Host name used in links in emails, including the single-use links for external users. It must be your site's public host name. |
| `RESERVED_SHORTCODES` | `sidekiq,settings,preview,.,..` | Initial list of reserved shortcodes seeded into Site settings (superadmins can change this at runtime in **Settings → Site settings**). `sidekiq`, `settings`, `.` and `..` stay reserved also when the list doesn't have them. |
| `BLOCKED_DOMAINS` | *(empty)* | Initial destination domain blocklist seeded into Site settings. Write internationalized domains in their ASCII form (`xn--...`). |
| `ALLOWED_DOMAINS` | *(empty)* | Initial optional destination domain allowlist seeded into Site settings. |
| `CASE_INSENSITIVE_SHORTCODES` | `true` | Initial setting for case-insensitive shortcode matching. Set it to `false` to keep codes that differ only by letter case apart. |
| `FILTER_BOT_CLICKS` | `true` | Initial setting for separating bot and link-preview hits from human clicks. |
| `FOOTER_TEXT` | `Berkman Klein Center for Internet & Society` | Initial footer text seeded into Site settings. An empty value hides the footer. When you upgrade, the migration copies the variable's current value into Site settings, after that the variable isn't read anymore. |

An empty value of `CASE_INSENSITIVE_SHORTCODES` or `FILTER_BOT_CLICKS` uses the default.

### Rate limit storage

Rate limit counters are kept in the Rails cache.

* With no cache configured, Rails uses a file cache in `tmp/cache`. That works for a single server.
* If you run brkmn on several servers or containers that don't share a `tmp` folder, configure a shared cache (for example memcached or Redis) with `config.cache_store`. Otherwise each server counts separately.
* If the cache store is `:null_store`, rate limits are not enforced.

### CORS

Allowing every origin (`*`) is safe from a cross-site request forgery point of view: the API only accepts tokens in the `Authorization` header and never uses cookies, so another website can't act as a signed-in user. Restrict `API_CORS_ORIGINS` if you only want your own tools to call the API from browsers.

## Email

Superadmins' **Create token for external user** and **Send new link** actions send email in the background from the web process (Active Job's `:async` adapter), so no Redis or separate worker is needed. Emails still waiting when the app restarts are lost, and failed deliveries are not retried: use **Send new link** if an email did not arrive. Make sure:

* SMTP is configured (the `SMTP_*` variables).
* `HOST` is set, so the links point at your site.

Email links use `https://` unless `RAILS_DISABLE_SSL` is set.

## Header authentication

If brkmn runs behind an authenticating proxy (`DEVISE_AUTH_TYPE=headers`), the proxy must let these paths through **without** its own sign-in:

* `/api/*`: API clients authenticate with tokens, not through the proxy, and external users collect their tokens under `/api/token_claim` because they have no proxy account.

## Security notes

* **No plaintext secrets stored:** brkmn stores only SHA-256 fingerprints of tokens and claim links.
* **Claim links:** the token in a claim link is sent as a `token` query parameter, which Rails replaces with `[FILTERED]` in request logs. The claim pages are served with `Cache-Control: no-store` and `Referrer-Policy: no-referrer`.
* **Claim emails in the job queue:** while a claim email waits to be sent, the job's arguments (including the link) are kept only in the web process's memory. The link is single-use and expires after 72 hours either way.
* **API-only accounts** can't sign in to the website or receive password reset emails. Signing in through CAS, SAML, or the header-authentication proxy turns them into regular accounts.
