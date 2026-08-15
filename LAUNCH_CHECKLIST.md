# Shatranj — launch checklist

Everything outstanding before the app goes live, in the order it matters.
Tick items off as you go.

---

## 1. Blockers — decide/fix before you submit

### [x] Stockfish GPL-3.0 — RESOLVED via server-side engine

**Decision: server-side Stockfish.** The app no longer bundles Stockfish; the
`stockfish` package has been removed. Grandmaster moves come from a Stockfish
HTTP service you deploy (see `/server`), called from
`lib/services/remote_engine_service.dart`. GPL obligations attach to what you
*distribute* (the app) — not to a service you operate — so the app ships no GPL
code and can stay closed-source. Remaining to-dos to close this out:

- [ ] Deploy the `/server` service — follow `server/DEPLOY.md` (one-click Render
      Blueprint via `render.yaml`, or Fly via `server/fly.toml`). Set a strong
      `API_KEY`.
- [ ] Build the app with `--dart-define=ENGINE_URL=...` and `ENGINE_KEY=...`
      (or set `lib/config.dart` defaults).
- [ ] Confirm `GET /health` returns `status: ok` and Grandmaster plays via the
      server on a real device.

> Not legal advice — confirm the setup with a lawyer before you publish.

### [ ] Confirm no real-money mechanics anywhere

Under India's Promotion and Regulation of Online Gaming Act, 2025, all online
*money* games are banned (skill or chance). The app must have **no entry fees,
no wagers, no cash prizes** — points and pride only. Re-check before launch that
nothing (including future promo copy or tournaments) introduces stakes. Keep the
"social/esports platform" framing in the store listing.

### [ ] Bot opponents — keep disclosure on

The Play Online lobby is seeded with bot personas (real users come later).
`kLabelBotsHonestly` in `lib/data/bots.dart` is **true**, which shows a small
"BOT" tag and a "practice opponents" note. Strongly recommend leaving it on:
Apple (Guideline 2.3.1) and Google both prohibit deceptive/fake accounts, and
presenting bots as real humans is a common cause of both review rejection and
user-trust blowback. Turn it off only with eyes open. When real multiplayer
ships, phase the bots out (or clearly separate "Bots" from "Players").

### [ ] App identity & store listing

- App name, icon, and package/bundle ID finalised (currently package `shatranj`).
- Screenshots, feature graphic, short + full description.
- A working, monitored support email (Play/App Store both require one publicly).
- Privacy policy URL (see item in section 3).

---

## 2. Engine & gameplay QA

### [ ] Grandmaster (server Stockfish) works on a real device
With `ENGINE_URL`/`ENGINE_KEY` set, verify Grandmaster fetches a move from the
server and that the "Grandmaster is thinking…" state clears every time. Check
latency on mobile data, not just Wi-Fi.

### [ ] Fallback path verified
Turn off the network (or leave `ENGINE_URL` empty) and confirm the Dart engine
takes over so a Grandmaster game never hangs.

### [x] Server rate limiting + usage logging — DONE
`/server` now rate limits per key/IP (429 + `Retry-After`, tune with `RATE_MAX`/
`RATE_WINDOW_MS`), logs one JSON line per request, and exposes `/stats`. Still
to do before public scale: keep `API_KEY` out of the repo (use `--dart-define`,
not a committed value), and move the limiter to Redis if you run >1 instance.

### [ ] Rules edge cases
Spot-check promotion (all four pieces), castling, en passant, stalemate vs
checkmate messaging, resign, rematch, and undo/new-game state resets.

### [ ] Scoring & leaderboard
Confirm a win adds +12 to the correct city, a draw +4, and that the India board
+ podium + "Fair" (per-capita) toggle all reflect it. Check persistence across
app restarts.

---

## 3. Store compliance & data

### [ ] Privacy policy
Even with only local storage today, both stores require a privacy policy URL.
State what you collect (currently: nothing off-device) and update it before you
add accounts/online play.

### [ ] Data safety form (Play) / App privacy (App Store)
Fill these to match reality. If/when you add online matchmaking, revisit.

### [ ] Licenses screen
List third-party licenses (`chess`, `chess_vectors_flutter`, `provider`,
`shared_preferences`, `http`) — all permissive. Flutter's `showLicensePage()`
covers these. Note: Stockfish (GPL-3.0) is not in the app; it runs on the
server, so no GPL attribution is required in the app bundle.

---

## 4. Nice-to-have before or shortly after launch

- Online city-vs-city matchmaking (the real wedge for India).
- Adjustable Stockfish strength (UCI_LimitStrength + Elo) for fairer lower tiers.
- Puzzles, daily games, clubs, regional chat.
- Sponsor-funded esports tournaments (prizes from sponsors, never player pools).
