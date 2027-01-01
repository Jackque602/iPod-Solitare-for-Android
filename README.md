# iPod Solitaire

A complete, fully offline Klondike Solitaire that faithfully recreates the
classic iPod click-wheel Solitaire experience — including its cumulative
money scoring — for **Android** (tuned for the Minimal Phone's monochrome
e-ink display and physical QWERTY keyboard, and for the Motorola Razr
cover display) and for **iOS**.

All artwork and code are original. Nothing is copied from Apple.

Both builds run the same rules and write the same save format, so a
gameplay-data backup moves between an Android phone and an iPhone in
either direction, and a given seed deals the identical game on both. The
iOS build lives in [`ios/`](ios/README.md).

## Features

- **Klondike Solitaire** with Draw 3 (default) and Draw 1 modes and full
  rule validation (alternating colors descending on the tableau,
  ace-to-king single-suit foundations, kings-only on empty columns,
  movable runs).
- **Original iPod money scoring**: every new deal costs $52, every card
  moved to a foundation earns $5, a finished game nets exactly **+$208**.
  The score is cumulative forever, may go negative, and is purely a score —
  no betting, banking, or gambling. See [docs/SCORING.md](docs/SCORING.md).
- **Undo** with exact score restoration, **hints** that cycle through
  productive moves, **restart deal**, **new game**, **deterministic shuffle
  seeds** (share a seed to replay the identical deal), and one-tap
  **auto-complete** once nothing is hidden.
- **Automatic save/restore**: the game persists after every move and
  resumes exactly where it was — without charging the $52 buy-in again.
- **Light and dark**: the board is two-tone, so dark mode is the same
  drawing with the tones swapped - no second set of card artwork. Theme
  follows the phone by default and can be pinned to Light or Dark in
  Settings; the widget follows the same choice.
- **Mini player**: keeps the whole board in the bottom half of the screen
  for one-handed play. Tap the strip above it to go back to full screen.
- **E-Ink mode (default)**: pure black-on-white UI, zero animations, no
  ripples, no gradients or shadows, stable layouts that only redraw changed
  regions, a coarse-by-default timer, and a manual **full-refresh** button
  to clear ghosting.
- **Monochrome card design** with six options for telling the "red"
  suits apart: fully inverted red cards - black face, white markings
  (default, unmistakable on 1-bit e-ink), outlined symbols, suit letters,
  all-filled, a traditional red-and-black deck for color screens, or
  **Classic green table** - green felt and fully drawn traditional
  faces: the rank and its pip side by side in the corner, the rank's own
  pip layout down the card, and a framed figure on every court card.
  Dark mode takes the whole table down with it - deeper felt, dark card
  faces, pale pips and a lightened red - rather than leaving columns of
  white card on a dark screen.

  The pip positions and the court figures live in the engine
  (`CardArt`), not in any one renderer, so the phone app, the widget and
  the iOS build all draw the same deck; `CardArtTest` and `CardArtTests`
  pin the same numbers on both sides.
- **Full keyboard play** on the Minimal Phone's QWERTY with configurable
  bindings for every action. See [docs/CONTROLS.md](docs/CONTROLS.md).
- **Adaptive layout**: the classic portrait board on tall screens, and a
  compact layout with a vertical action rail for near-square or wide
  screens such as the Motorola Razr cover display - with safe-area
  insets keeping the board clear of its camera cutouts.
- **Playable widget**: a tap-playable Solitaire board as a home-screen
  widget - designed to run as a full-screen cover-display panel on the
  Motorola Razr. Tap a pile to pick up, tap again on the same column to
  grab a deeper run, tap a destination to drop; Undo, Auto and New
  buttons included. It plays against the same save as the app, both
  stay in sync, and every rule (scoring, achievements, undo refunds)
  applies identically.
- **Statistics**: cumulative score with high/low water marks, wins, losses,
  streaks, moves, time, foundation cards, best/worst/average game score,
  per-game history, and two leaderboards - your five **fastest wins** and
  your five **fewest-move wins**. Every win screen also shows games
  played, games won and your win rate.
- **Gameplay data export/import**: one JSON file backs up statistics,
  settings, achievements and the deal in progress (with its full undo
  history); import restores it exactly - on the same phone or a
  different one.
- **Achievements**: the Grand Tour (win with the foundations in all 24
  possible suit orders, with progress tracking), Single Pass (win
  without turning the waste over), and the three Kings' Court deals
  (all four kings face up at once on the leftmost four, rightmost four,
  or alternating columns).

## Project layout

| Module | Contents |
|---|---|
| `engine/` | Pure Kotlin (zero Android dependencies): rules, dealer with deterministic shuffle, scoring, undo/replay, hints, auto-complete, session bookkeeping, statistics, keyboard/cursor models, JSON codecs. Fully unit tested on the JVM. |
| `app/` | Jetpack Compose UI (MVVM): `GameViewModel` + DataStore persistence + monochrome Compose views, dialogs, and keyboard wiring. JVM unit tests for the ViewModel and instrumented Compose UI tests. |
| `ios/` | The iOS build: a Swift port of the engine (with its own test suite, including tests that replay real Android saves), a SwiftUI app, and an interactive WidgetKit board. See [ios/README.md](ios/README.md). |

The split is deliberate: every game rule, score calculation and
persistence format lives in `engine` where it is exhaustively tested
(100+ tests), and the Android layer stays a thin shell.

## Building

See [BUILDING.md](BUILDING.md). Short version: open in Android Studio and
run, or `./gradlew :app:assembleDebug`. CI builds the debug APK and runs
the full test suite on every push (see `.github/workflows/build.yml`);
the APK is downloadable from the workflow's artifacts.

## Documentation

- [BUILDING.md](BUILDING.md) — build, test, and install instructions
- [docs/CONTROLS.md](docs/CONTROLS.md) — touch and keyboard controls, rebinding
- [docs/SCORING.md](docs/SCORING.md) — the iPod money scoring rules in detail
