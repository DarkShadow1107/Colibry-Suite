# Colibry Game Center

Colibry Game Center is the suite's standalone, offline-first arcade app. It is
version **0.95 Beta** and contains every game that previously lived inside
Colibry Phone, plus four new quick-play games.

## Included games

### Ported from Colibry Phone

- Tetris — ghost piece, next queue, level progression, line scoring
- Noughts — VS AI or pass-and-play with easy and smart AI
- Memory Match — 6, 8, or 12 pair boards with star ratings
- Reflex — combo multiplier, golden targets, bombs, and difficulty modes
- Space Orbit — touch/drag arcade shooter with waves, lives, and power-ups
- Flappy Jet — tap-to-fly obstacle run with increasing speed
- 2048 — swipe puzzle with undo, best score, and win tracking

### New in 0.95 Beta

- Minesweeper — safe first reveal, flags, timer, and board streaks
- Connect Four — pass-and-play or versus a tactical CPU
- Simon Pulse — pattern memory with progressive rounds
- Color Rush — rapid color recognition with combo scoring

All progress is stored locally with `shared_preferences`. No network access,
account, or external game engine is required. Flutter owns the portable UI and
game loops; Android uses a minimal Kotlin `FlutterActivity` entry point.

## Run locally

```text
flutter pub get
flutter run
```

The suite-level `build_all.ps1` and `collect_arm64.ps1` scripts include Game
Center. This app was added without changing the Colibry Phone directory.
