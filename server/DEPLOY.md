# Deploying the Shatranj engine server

Goal: get the Stockfish server live on a URL, then point the app at it so
Grandmaster plays at full strength. Until this is done, the app quietly uses its
on-device Dart engine — nothing breaks, Grandmaster is just weaker.

You only need this deployed **once**. Pick ONE option below.

---

## Prerequisites

- The project pushed to a GitHub repo (the whole `shatranj/` folder, so the repo
  contains both the app and `server/`).
- A free account on Render **or** Fly.io.

---

## Option A — Render (easiest, recommended)

1. Push the repo to GitHub if you haven't:
   ```powershell
   cd C:\Users\RAHUL\flutter-projects\shatranj
   git init
   git add .
   git commit -m "Shatranj + engine server"
   git branch -M main
   git remote add origin https://github.com/<you>/shatranj.git
   git push -u origin main
   ```
2. Go to <https://dashboard.render.com> → **New** → **Blueprint**.
3. Connect your GitHub and pick the `shatranj` repo. Render detects
   `render.yaml` and shows a service called **shatranj-engine**. Click **Apply**.
4. Wait for the build (installs Stockfish + Node, ~3–5 min). When it's live,
   open the service → **Environment** → copy the auto-generated **API_KEY**
   value. Your URL is shown at the top, like
   `https://shatranj-engine.onrender.com`.
5. Test it (below).

Note: the `starter` plan ($7/mo) stays warm. The `free` plan works but sleeps
when idle, so the first move after a pause falls back to the Dart engine while
the server wakes — fine for testing.

---

## Option B — Fly.io (always-on capable, closest to India)

1. Install the CLI and sign in:
   ```powershell
   iwr https://fly.io/install.ps1 -useb | iex
   fly auth signup   # or: fly auth login
   ```
2. From the server folder, launch (it reads `fly.toml`):
   ```powershell
   cd C:\Users\RAHUL\flutter-projects\shatranj\server
   fly launch --copy-config --no-deploy
   ```
   Accept the app name/region when prompted (region `sin` = Singapore).
3. Set a strong API key and deploy:
   ```powershell
   fly secrets set API_KEY=$(python -c "import secrets;print(secrets.token_urlsafe(32))")
   fly deploy
   ```
   (If `python` isn't handy, just type any long random string.)
4. Your URL is `https://shatranj-engine.fly.dev` (shown after deploy).

---

## Verify it works

Replace URL + key with yours:

```powershell
# health — should say {"status":"ok",...}
curl https://YOUR-HOST/health

# a real move from the start position — should return e.g. {"from":"e2","to":"e4",...}
curl -X POST https://YOUR-HOST/bestmove `
  -H "content-type: application/json" `
  -H "x-api-key: YOUR_API_KEY" `
  -d '{"fen":"rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1","movetimeMs":1000}'
```

If `/health` shows `status: starting` for more than a minute, check the service
logs — usually the Stockfish binary path. In the Docker image it's
`/usr/games/stockfish` (already set).

---

## Point the app at it

Run the app with your URL + key baked in:

```powershell
cd C:\Users\RAHUL\flutter-projects\shatranj
flutter run `
  --dart-define=ENGINE_URL=https://YOUR-HOST `
  --dart-define=ENGINE_KEY=YOUR_API_KEY
```

For release builds, use the same `--dart-define`s with `flutter build apk` /
`flutter build appbundle`. (Or hard-code the defaults in `lib/config.dart`, but
keep the key out of a public repo — prefer the build flags.)

Now open a Grandmaster game: moves come from Stockfish. Turn off Wi‑Fi to confirm
the Dart-engine fallback still works.

---

## Cost / scaling notes

- One `POOL_SIZE=2` instance handles many casual users (each move is ~1.5 s of
  CPU). Scale `POOL_SIZE` up, or add instances, as you grow.
- The limiter is per-instance and in-memory; for multiple instances move it to
  Redis (see `server/README.md`).
- Keep `API_KEY` secret — set it in the host dashboard / `fly secrets`, and pass
  it to the app via `--dart-define`, never committed to a public repo.
