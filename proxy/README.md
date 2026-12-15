# Job API proxy

A tiny Cloudflare Worker (free plan) that forwards job searches to the
[Jooble API](https://jooble.org/api/about) so the API key never ships inside the app.

## Endpoints

| Method | Path | Body | Result |
|---|---|---|---|
| POST | `/search` | `{"keywords":"flutter","location":"Berlin","page":1,"radius":25}` | `{"totalCount":n,"page":1,"source":"jooble","jobs":[{id,title,company,location,snippet,salary,type,link,updated}]}` |
| GET | `/health` | - | `{"ok":true,"configured":true}` |

Errors: `400` bad input, `503` key not configured, `502` Jooble failed. The app falls back to the
labeled sample job database on any error and tells the user.

## Deploy

1. Get a free key at <https://jooble.org/api/about>.
2. `npm install -g wrangler` and `wrangler login`.
3. From this folder: `npx wrangler secret put JOOBLE_API_KEY` (paste the key), then `npx wrangler deploy`.
4. Run the app with `--dart-define=USE_FAKES=false --dart-define=JOB_PROXY_URL=https://resumecraft-job-proxy.<you>.workers.dev`.

## Test

```bash
npm --prefix proxy test     # mocked Jooble responses, no key or network needed
```

Listings can be from any country Jooble covers. They have no coordinates, so the app places them
on the map by geocoding the city name (approximate positions).
