# Shatranj ♟️

Play for your city. Rule the India board.

A mobile chess app (Flutter) focused on India: every game you win adds points to
**your city**, and cities compete for the top 3 on a national leaderboard. The
computer opponent headlines a **Grandmaster** mode — a strong, deep-searching AI.

Built to be compliant with India's **Promotion and Regulation of Online Gaming
Act, 2025** — **no entry fees, no cash prizes**. Points and pride only, as a
social/esports platform.

## What powers it

- **Rules:** the `chess` package (fully legal moves, castling, en passant,
  promotion, check/checkmate/stalemate, FEN).
- **Graphics:** `chess_vectors_flutter` vector piece set on a classic wood board.
- **AI:**
  - **Grandmaster = real Stockfish, on your server.** The app calls a small
    Stockfish HTTP service (see [`/server`](server/README.md)) via
    `lib/services/remote_engine_service.dart`. Genuine top-engine strength — far
    beyond human GMs — and because the engine runs server-side, the app ships
    **no GPL code** and can stay closed-source.
  - **Fallback / lower levels = Dart engine.** `lib/services/chess_ai_service.dart`
    is an isolate-based alpha-beta + PVS engine (quiescence, killer moves,
    history heuristic, check extensions, PST/pawn-structure/king-safety eval,
    opening book). It powers Easy/Medium/Hard, and automatically takes over for
    Grandmaster whenever the server isn't configured or is unreachable — so the
    game always works, even offline.

## Features

- Grandmaster (very hard) computer opponent as the headline mode, plus Easy /
  Medium / Hard.
- **Play Online lobby** seeded with bot personas across Indian cities (varied
  ratings → varied strength) so the app feels populated before it has real
  users. Live "online" dots, quick-match with a realistic connecting delay, and
  wins earn city points. Strength varies by the bot's rating so newcomers can
  win some games; the 2000+ bots route to the Grandmaster (Stockfish) engine.
  A discreet "BOT" tag is shown by default (`kLabelBotsHonestly` in
  `lib/data/bots.dart`) — recommended for trust and app-store compliance.
- Pass & Play (two players, one phone) with automatic board flip.
- India city leaderboard with a top-3 podium.
- "Fair" toggle ranks cities by points-per-million people so smaller cities can
  still reach the top 3.
- Onboarding (name + city), profile, stats, rating, and local persistence.
- **Live move list** (SAN notation ticker) so you can always see what was played.
- **Clear opponent-move cue**: the status bar announces "Grandmaster played Nf3",
  the destination square gets a bright ring, and the move lands with a haptic buzz.
- **Takeback** (undoes the engine's reply + your move) and rematch.
- **Sound effects** for move / capture / check / game-over (synthesized WAVs in
  `assets/sounds/`), with an on/off toggle in Profile.
- **Flip-board button** in the play screen app bar.
- **Profile avatars** — pick an emoji avatar (Profile → tap avatar); shown on
  home, profile, and your player bar during games.
- Captured-piece trays with a **material-advantage** indicator (e.g. +3),
  legal-move dots, promotion picker, check/checkmate messaging.

## Run it

```powershell
cd C:\Users\RAHUL\flutter-projects\shatranj
flutter create .      # generates android/ios platform folders (first time only)
flutter pub get
flutter run            # with your device connected
```

If the device isn't picked automatically: `flutter devices`, then
`flutter run -d <device-id>`.

### Grandmaster engine (server)

Grandmaster strength comes from a Stockfish server you deploy — see
[`server/README.md`](server/README.md). Once it's live, run the app with your
URL and key:

```powershell
flutter run `
  --dart-define=ENGINE_URL=https://your-host `
  --dart-define=ENGINE_KEY=your-long-secret
```

(or set the defaults in `lib/config.dart`). Until then, Grandmaster uses the
on-device Dart engine automatically — nothing breaks.

## Project structure

```
lib/
  main.dart                     App entry + onboarding gate
  theme.dart                    Colors & Material theme
  services/chess_ai_service.dart  Isolate AI (alpha-beta/PVS, book, quiescence)
  data/regions.dart             India city seed data + scoring model
  state/app_state.dart          Profile, stats, city leaderboard, persistence
  widgets/promotion_picker.dart Promotion dialog (vector pieces)
  screens/
    onboarding_screen.dart      Name + city
    home_screen.dart            Bottom nav + Play hub (Grandmaster headline)
    play_screen.dart            Wood board, vector pieces, AI/pass-play, scoring
    leaderboard_screen.dart     India city board + podium
    profile_screen.dart         Stats, contribution, reset
```

## Roadmap

- Online matchmaking — city-vs-city rivalries (the real wedge for India).
- Add states alongside cities; re-enable a country layer for a later global push.
- Puzzles, daily games, clubs, and regional chat.
- Sponsor-funded esports tournaments (prizes from sponsors, never player pools).
- Adjustable Stockfish strength (UCI_LimitStrength + Elo) for fairer lower tiers.

## Licensing

Stockfish is **GPL-3.0**. This project keeps it **server-side** (see
[`/server`](server/README.md)) precisely so the distributed app contains no GPL
code and can stay closed-source: GPL obligations attach to what you *distribute*
(the app), not to a service you operate. Stockfish is GPL, not AGPL, so running
it as a network service doesn't require publishing the server's source either.

The app's own dependencies (`chess`, `chess_vectors_flutter`, `provider`,
`shared_preferences`, `http`) are permissively licensed. General info, not legal
advice — confirm with a lawyer before release.

## Note

The chess rules, vector piece rendering, and the Dart fallback engine are
adapted from the same proven approach used in the Law n Pocket app. Grandmaster
strength is provided by the native Stockfish engine.
