# purl-funnel

Anonymous aggregate counts for Purl (from 1.5.2); it replaces TelemetryDeck. The design follows the Kartuli funnel worker (`kartuli-funnel`), and like Pashmak's `pashmak-funnel` it is one worker and one D1 database per app. The server adds reports up and never stores a person, a device or an IP address. Rows carry an `app` column so the counts could later move into a shared database without a migration.

## What gets stored

One D1 row per bucket:

| Column | Meaning |
|---|---|
| `app` | `purl` |
| `name` | Event name from `events.json` |
| `version` | App marketing version, such as `1.5.2` |
| `region` | Two-letter region from the device settings, or `ZZ` |
| `lang` | UI language subtag (`en`, `tr`, `de`, `fr`, `es`, `ja`, `ko`), or `und` |
| `env` | `appstore`, `testflight` or `debug` |
| `day` | UTC day, `yyyy-MM-dd` |
| `level` | Level number (1–200 one by one, then in tens), chapter, or gold thread length; `0` when unused |
| `detail` | A short value from the allow-list (level kind, offer:source, badge id …); empty when unused |
| `n` | How many reports fell in that bucket |

`events.json` is the allow-list. A report whose name, level or detail does not fit it is dropped, and fields other than the ones above are ignored, so a client bug cannot start storing an identifier. The app's unit tests (`SnakedokuTests/AnalyticsTests.swift`) read the same file and fail if any count the app makes would be dropped.

The connecting IP is hashed and used only as an in-memory rate-limit key (120 requests a minute per address, per isolate). It is never written to D1. Workers Logs are off in `wrangler.toml`.

## Endpoints

`POST /e` with `Content-Type: application/json`, at most 20 events and 8 KB:

```json
{ "app": "purl", "events": [
  { "name": "level_done", "level": 12, "version": "1.5.2", "region": "TR", "lang": "tr",
    "env": "appstore", "day": "2026-12-25", "n": 1 }
] }
```

The phone adds up identical counts before sending, so `n` can be more than 1 (at most 1000). Returns `{"accepted": N}`; malformed JSON or an unknown app is `400`; a flood is `429`.

`GET /summary?app=purl` needs `Authorization: Bearer <token>`. The token is a short-lived GitHub Actions OIDC token with audience `purl-funnel` whose `repository` claim is `keremsek99-wq/studio-hq` (`src/oidc.ts` checks issuer, audience, expiry, repository and the RS256 signature against GitHub's published keys). An optional `SUMMARY_TOKEN` secret, if one is ever set on the worker, is accepted too; none is set today. Optional: `env=appstore`, `version=1.5.2`, `from=` / `to=` (days), `name=level_done`, `by=` any of `version,region,lang,env,day,level,detail` (default `level,detail,env`). Returns `{"group": [...], "rows": [...]}` with `n` summed per group, up to 5000 rows.

`GET /health` returns `{"ok":true}`.

## Deploy

The live worker was set up on 25.12.2026 from the Cloudflare dashboard (account "Kerem_sekerci@hotmail.com's Account"), with no API token:

1. D1 → create `purl-funnel` (id in `wrangler.toml`) and run `migrations/0001_counts.sql` in its console.
2. Workers → create `purl-funnel`, Settings → Observability → Workers Logs off, Bindings → D1 `DB` → `purl-funnel`.
3. Edit code → paste the one-file bundle → Deploy. Build the bundle with `npx wrangler deploy --dry-run --outdir dist --minify` and paste `dist/index.js`.
4. Check `/health` → `{"ok":true}`, a `POST /e` → `{"accepted":1}`, and `/summary` without a token → `401`.

A code change repeats step 3. A new table or column needs its migration run in the D1 console first.

The **funnel-worker** workflow can deploy from GitHub instead (Run workflow → `deploy` = true) once the repo has `CLOUDFLARE_API_TOKEN` (Workers + D1 edit) and `CLOUDFLARE_ACCOUNT_ID`; it skips the summary token step when `FUNNEL_SUMMARY_TOKEN` is empty. Its test job runs on every push either way.

The app sends to `https://purl-funnel.ilmek-oyun.workers.dev/e` (`PurlFunnelEndpoint` in `Config/Info.plist`). If the deploy reports another address, change that key before shipping. Clearing the key turns sending off.

Free plan: Workers allow 100,000 requests a day and D1 100,000 rows written a day; above that D1 writes fail until midnight UTC (the app keeps unsent counts and retries). The phone batches and merges counts, so this is far away at Purl's size. The Workers Paid plan ($5/month) lifts it.

Local work:

```bash
npm ci
npm test            # validation, summary query, rate limit, token compare, OIDC check
npm run check       # wrangler types + tsc
```

## Limits

Anyone who can see the ingest address can post counts; the app has to contain it, so totals can be inflated. The rate limit only slows that down. There is no client secret: a secret shipped in an app is not secret, and a per-install id is exactly what this design does not collect. Read the numbers as a funnel, and keep `env=testflight` and `env=debug` out of App Store totals.
