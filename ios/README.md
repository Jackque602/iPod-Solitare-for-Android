# iPod Solitaire for iOS

The iOS build of the same game: Klondike Solitaire with the original iPod
click-wheel money scoring, in the same monochrome card design, sharing the
same save format as the Android app.

## What's here

| Path | Contents |
|---|---|
| `Engine/` | Swift package with the complete game engine: rules, deterministic dealer, scoring, undo/replay, hints, auto-complete, session bookkeeping, statistics, achievements, settings, cursor model, JSON codecs. No UIKit or SwiftUI - pure logic, fully unit tested. |
| `App/` | SwiftUI app: adaptive board, dialogs, persistence, export/import. |
| `Widget/` | WidgetKit extension: a tap-playable board on the home screen (iOS 17 interactive widgets). |
| `Shared/` | Code compiled into both the app and the widget: the store, card views, tap logic, formatting. |
| `project.yml` | XcodeGen spec - the `.xcodeproj` is generated, not committed. |

## Building

You need a Mac with Xcode 15 or newer (iOS 17 SDK).

```bash
brew install xcodegen          # once
cd ios
xcodegen generate              # writes Solitaire.xcodeproj
open Solitaire.xcodeproj
```

Then pick your iPhone (or a simulator) and press Run. From the command
line:

```bash
# Engine tests - no Xcode project needed, runs anywhere Swift does
swift test --package-path ios/Engine

# Build app + widget for the simulator
cd ios && xcodebuild build -scheme Solitaire \
  -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO
```

CI runs both of these on every push (`.github/workflows/ios.yml`).

### Installing on your own iPhone

- **Free Apple ID**: in Xcode, *Signing & Capabilities* → pick your
  personal team, change the bundle identifier to something unique (e.g.
  `com.yourname.solitaire`, and the widget to `…​.solitaire.widget`), then
  Run with the phone connected. Free provisioning expires after 7 days,
  after which you re-run to reinstall.
- **Paid Apple Developer account** ($99/yr): the same, plus TestFlight if
  you want over-the-air installs.
- The App Group (`group.com.jackque.solitaire`) is what lets the widget
  and the app share one save. If your provisioning profile does not carry
  it, the app still works - `SolitaireStore` falls back to its own
  storage - but the widget then shows its own separate game.

There is no sideload-by-link equivalent of the Android APK: iOS requires
the app to be signed for your device, which needs a Mac (or a paid
signing service).

## Feature parity with the Android build

Everything gameplay-related is identical, because both platforms run the
same rules and the same wire formats:

- Klondike with Draw 3 (default) and Draw 1, full rule validation
- iPod money scoring: −$52 per deal, +$5 per foundation card, +$208 for a
  completed game, cumulative and able to go negative
- Undo with exact score refunds, hints, auto-complete, seeded deals
- Statistics, the five achievements and the Grand Tour progress board
- The same six card designs, including the traditional red-and-black
  deck (`COLOR`) and the classic green table (`CLASSIC`)
- Gameplay-data export/import in the **same JSON format**, so a backup
  taken on Android imports here and vice versa
- Light / dark / match-system appearance, with the whole board inverting
- The mini player: a half-height board for one-handed play
- The win screen's games-played/won/win-rate summary, and the fastest-win
  and fewest-move leaderboards in Statistics

Platform differences, all deliberate:

| Android | iOS |
|---|---|
| Back button undoes a move | **Shake to undo** (plus the Undo button) |
| E-Ink mode on by default, with a full-refresh button | "Reduced motion" setting, off by default - iPhone screens are not e-ink |
| Hardware QWERTY keyboard with rebindable keys | Same key map for iPad hardware keyboards; rebinding UI is Android-only for now |
| Widget can be a full-screen Razr cover panel | Widget is a large home-screen widget (iOS has no equivalent panel slot) |

### Dark mode

Dark mode is a true inversion rather than a second set of artwork: every
colour comes from `BoardPalette`, so cards become light-on-dark and the
"inverted red suit" style flips with them - red cards are the light ones
on a dark board. Android has the identical palette in
`ui/theme/Theme.kt`, and its widget repeats the same values in
`widget/WidgetTheme.kt` because RemoteViews cannot read a Compose theme.

### Mini player

Neither platform lets the app resize its own window, so the mini player
is an in-app mode: the game draws in the bottom half of the screen and
leaves the top half empty, which puts every pile within thumb reach. The
halved play area is short and wide, so the board automatically uses the
same compact layout as landscape, with the buttons in a side rail. Tap
the strip above the board to go back to full screen.

## Cross-platform saves

`AndroidInteropTests` pins this down with real Android output: a saved
game, a statistics export and a full backup captured from the Kotlin
engine are decoded here, replayed, and checked to land on exactly the
position, score and settings Android reported. The seeded shuffle is
pinned by the same golden-master deal as the Android `GoldenDealTest`, so
**the same seed deals the same game on both platforms**.

One quirk worth knowing: Android tags a move's type with `"t"` inside
saved games but `"type"` inside exported backups (two differently
configured serializers). The Swift decoder accepts both and encodes
whichever the context calls for.
