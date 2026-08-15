# Shatranj Stockfish server

Runs the Stockfish chess engine and exposes a tiny HTTP API. The app calls this
for **Grandmaster** moves, so the GPL engine never ships inside your app — your
Flutter app can stay closed-source.

> Why this keeps you closed-source: Stockfish is **GPL-3.0**, whose obligations
> attach to *distribution*. You distribute your app, not the engine — the engine
> only runs on a server you operate. Stockfish is GPL, not AGPL, so operating it
> as a network service does not require publishing this server's source either.
> (General info, not legal advice.)

## API

`GET /health` → `{ "status": "ok", "poolSize": 2 }`

`POST /bestmove`
- Headers: `content-type: application/json`, and `x-api-key: <API_KEY>` if you set one.
- Body: `{ "fen": "<FEN>", "movetimeMs": 1500 }`
- 200 → `{ "bestmove": "e2e4", "from": "e2", "to": "e4", "promotion": "q"? }`
- 400 invalid FEN · 401 bad key · 422 no move (game over) · 429 rate limited · 503 engine not ready

`GET /stats` (requires `x-api-key` if set) → usage counters + uptime.

### Rate limiting & logging

- Each request is rate limited per API key (or per IP if no key) — `RATE_MAX`
  requests per `RATE_WINDOW_MS` (default 60/min). Over the limit returns **429**
  with a `Retry-After` header.
- Every request logs one structured JSON line to stdout
  (`{t, ip, method, path, status, ms}`) — grep it or ship it to your log service.
- `GET /stats` returns running totals (`total`, `ok`, `errors`, `rateLimited`,
  `byStatus`, `uptimeSec`).
- The limiter is in-memory (per instance). If you scale to multiple instances,
  move it to Redis.

## Run locally (needs a Stockfish binary)

```bash
# macOS: brew install stockfish   |   Debian/Ubuntu: apt-get install stockfish
cd server
npm install
API_KEY=dev-secret STOCKFISH_PATH=$(which stockfish) npm start
# → http://localhost:8080
```

## Run with Docker (binary included)

```bash
cd server
docker build -t shatranj-engine .
docker run -p 8080:8080 -e API_KEY=your-long-secret shatranj-engine
```

## Deploy (Render / Railway / Fly / any Docker host)

1. Push this `server/` folder to a repo (or the whole project).
2. Create a new **Web Service** from the Dockerfile.
3. Set env vars: `API_KEY` (required — a long random string), optionally
   `POOL_SIZE`, `MAX_MOVETIME_MS`, `SF_THREADS`, `SF_HASH_MB`.
4. Deploy, then hit `https://<your-host>/health` to confirm `status: ok`.

## CI/CD (GitHub Actions)

`.github/workflows/server.yml` runs on every push/PR that touches `server/`:

1. **Test** — `npm ci` + `npm test` (validation, rate limiter, usage tracker,
   and a mock engine round-trip).
2. **Build & push** (on `main`) — builds the Docker image and pushes it to the
   GitHub Container Registry at `ghcr.io/<owner>/<repo>-engine:latest`.
3. **Deploy** (on `main`) — if you add a repo secret **`DEPLOY_HOOK_URL`**
   (a Render/Railway/Fly deploy hook), it POSTs to it to roll out the new image.
   No secret = image is pushed but no deploy is triggered (safe default).

To use the pushed image directly, point your host at
`ghcr.io/<owner>/<repo>-engine:latest` instead of building from the Dockerfile.
Nothing else is required — GHCR auth uses the built-in `GITHUB_TOKEN`.

## Point the app at it

Build the Flutter app with your URL + key:

```bash
flutter run \
  --dart-define=ENGINE_URL=https://your-host \
  --dart-define=ENGINE_KEY=your-long-secret
```

(or edit the defaults in `lib/config.dart`). If the URL is empty or the server
is unreachable, the app automatically falls back to its on-device Dart engine,
so it always works — even offline.

## Config (env vars)

See `.env.example`. Key ones:
- `API_KEY` — shared secret; required on `/bestmove` when set.
- `POOL_SIZE` — number of engine processes (concurrency). Start with 1–2.
- `MAX_MOVETIME_MS` — clamps how long a search may run (default 4000).
- `STOCKFISH_PATH` — path to the binary (Docker: `/usr/games/stockfish`).
- `SF_THREADS`, `SF_HASH_MB`, `SF_SKILL` — engine tuning.

## Files

```
server/
  index.js            HTTP API (express) + auth + FEN/movetime guards + /stats
  engine.js           UCI process wrapper + engine pool/queue
  middleware.js       rate limiter + usage tracker/logger
  Dockerfile          node:20-slim + apt stockfish
  package.json
  .env.example
  mock-stockfish.js   test-only fake engine (excluded from the image)
```

## Notes

- One search per engine process; the pool + FIFO queue handle concurrency.
- Rate limiting and request logging are built in (see above). For heavy public
  scale, add Redis-backed limits and an auth layer beyond the shared API key.
- `mock-stockfish.js` is only for local testing and is excluded via
  `.dockerignore`.
