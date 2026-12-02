# Mandaza

A native iOS, Android, watchOS, Wear OS, and tvOS app that draws animated hexagonal-loop
mandalas in real time. On iPhone and iPad it ships Home Screen / StandBy
widgets and exports wallpaper-resolution images. On Apple Watch it runs as
a live companion face; an experimental Wear OS companion uses the same
deterministic engine but is not part of the supported release. On Apple TV it runs as a fullscreen ambient
experience with on-screen quick controls (Apple TV has no third-party
WidgetKit surface).

The art runs on your device, with no analytics or account. The
Google Play and Amazon builds make no network requests; the direct-download
build checks the Mandaza release catalog once per day for updates.

## Platforms in this repository

| Platform | Source | Build with |
|---|---|---|
| iOS / iPadOS app, widgets | `Mandaza/`, `MandazaWidgets/`, `MandazaCore/` | XcodeGen + Xcode, scheme `Mandaza` |
| Apple Watch companion | `MandazaWatch/`, `MandazaCore/` | built and embedded with the iOS app |
| Apple TV (MandazaTV) | `MandazaTV/`, `MandazaCore/` | XcodeGen + Xcode, scheme `MandazaTV` |
| Android phone / tablet | `android/app`, `android/core` | Gradle, `:app` (flavors `direct`, `play`, `amazon`) |
| Fire TV / Android TV | `android/tv`, `android/core` | Gradle, `:tv` |
| Wear OS (experimental) | `android/wear`, `android/core` | Gradle, `:wear` |
| Samsung TV (Tizen) | `samsung/tizen` | Tizen Studio CLI |

## Where to get it

- Website: [mandaza.app](https://mandaza.app/)
- iPhone, iPad and Apple Watch: [Mandaza on the App Store](https://apps.apple.com/us/app/mandaza/id6768237815)
- Apple TV: [MandazaTV on the App Store](https://apps.apple.com/us/app/mandazatv/id6768536771)
- Android (direct download): [dr.eamer.dev/downloads/apps/mandaza](https://dr.eamer.dev/downloads/apps/mandaza/)
- F-Droid release repository: [dr.eamer.dev/downloads/fdroid](https://dr.eamer.dev/downloads/fdroid/)
- Fire TV: MandazaTV on the Amazon Appstore

## Features

- **Animated canvas.** SwiftUI `Canvas` + `TimelineView` renders a fresh
  hexagonal-loop pattern on every canvas tap, stroking each loop
  progressively with optional glow (off by default; regenerate may turn on a
  soft bloom less than half the time).
- **12 palettes.** Aurora, Sunset, Ember, Bioluminescent, Vaporwave,
  Cyberpunk, Risograph, Oxblood, Canopy, Dichromat, Amber, Terrain.
- **Zen Mode.** The center footer button opens a large clock over the mandala,
  with optional auto-regenerating patterns. Choose digital, stacked, or
  editorial clock forms, then adjust opacity, type, size, and one of eight
  positions.
- **Music responsivity.** In Zen, optional microphone input makes the pattern
  pulse and speed up with the beat. Adjust the response with the Reactivity
  slider. Audio is never recorded or stored.
- **Tilt parallax.** Amount slider, depth-layer contrast, invert depth,
  and axis lock (both / horizontal / vertical). Brighter strokes sit nearer
  by default; Zen adds a faint long-period sway at rest. Reduce Motion
  disables sampling.
- **Canvas look.** Choose Void (neon on black) or Paper (an experimental light
  theme with warm parchment and soft ink shadows).
- **Footer.** History, Favorites, Zen, Settings, and Save.
- **Favorites.** Heart any mandala to keep it; favorites cycle into widget
  rotation automatically. Loading a favorite or **Previous** snapshot also
  restores density, geometry, and stroke look from the saved `EngineConfig`.
- **Density + geometry controls.** Adjust pattern density and geometry.
- **Widgets**
  - StandBy (`.systemLarge` / `.systemExtraLarge`) with time HUD
  - Home Screen (`.systemSmall` / `.systemMedium`)
  - Each widget instance is configurable via Edit Widget: palette, rotation
    interval, show-time toggle.
- **Apple Watch companion.** Live face, tap to regenerate, Digital Crown
  for palettes, long-press settings, auto-mirror from iPhone, Send to Watch.
- **`mandaza://`** URL scheme. Tap a widget to open the app at that exact
  seed.
- **Export** to Photos at the current screen's size, or at iPhone Pro Max /
  Standard, iPhone Duo open / folded, iPad and Square 4K presets
  (`MandazaCore/MandazaExportSizes.swift`).
  Rendering is off-main via `UIGraphicsImageRenderer`, so the UI never
  hangs while saving.
- **Accessibility.** VoiceOver labels on every control, `accessibilityReduceMotion`
  honored (skips animation, disables auto-regen), `isLuminanceReduced`
  pauses the engine during Always-On.
- **Tangles, a bonus puzzle** (iPhone, iPad and Android phones and tablets).
  The Bonus row at the top of Tune opens Tangles full screen: turn hexagonal
  tiles until every line closes, and each solved board grows into a whole
  Mandaza. It is the web game from
  [game-riffs](https://github.com/lukeslp/game-riffs) (`loop/`, MIT), bundled
  and played offline in a web view that reads only its own files. See
  [Tangles](#tangles) below.

## Build

```sh
brew install xcodegen          # if you don't already have it
xcodegen
open Mandaza.xcodeproj
```

From the command line:

```sh
xcodegen
xcodebuild -scheme Mandaza \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  build

xcodebuild -scheme Mandaza \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  test
```

The project file is generated: `project.yml` is the source and
`Mandaza.xcodeproj` is not committed. `project.yml` carries the owner's
`DEVELOPMENT_TEAM` and the `com.lukesteuber.mandaza` bundle IDs; to run on a
device or archive under your own account, change those to your own team and
identifiers. Simulator builds and tests need no signing.

The shared engine also builds as a Swift package, and its tests run on macOS
without a simulator:

```sh
cd MandazaCore && swift test
```

**Release archives:** `scripts/archive.sh` regenerates the project with XcodeGen,
runs **unit tests** on the iPhone 17 simulator (override with `SKIP_TESTS=1` to
skip), then produces `build/Mandaza.xcarchive`. `scripts/archive-tvos.sh` runs a
tvOS Simulator **Debug build** smoke first (same skip flag), then archives
the standalone `MandazaTV` scheme. See [Apple signing and uploads](#apple-signing-and-uploads)
for signing setup.

### Apple TV (tvOS)

```sh
xcodegen
xcodebuild -scheme MandazaTV \
  -destination 'platform=tvOS Simulator,name=Apple TV 4K (3rd generation)' \
  build
```

**TestFlight / App Store (tvOS).** MandazaTV is a separate Apple TV product,
[Apple ID 6768536771](https://apps.apple.com/us/app/mandazatv/id6768536771),
with bundle ID `com.lukesteuber.mandaza.tv`:

> The `TV_OS` 1.0 draft under the unified `com.lukesteuber.mandaza` App Store
> record is an abandoned duplicate. Ignore it permanently: do not attach a
> build, upload metadata, or submit it. Any Apple TV maintenance belongs only
> to the standalone MandazaTV record above.

```sh
scripts/archive-tvos.sh
scripts/export-ipa-tvos.sh
scripts/upload-testflight.sh --tvos
```

`export-ipa*.sh` reads `scripts/ExportOptions.plist`, which carries the owner's
team ID; change it to your own to export under your account.
`upload-testflight.sh` needs your own App Store Connect API key or app-specific
password; see [Apple signing and uploads](#apple-signing-and-uploads).

### Apple signing and uploads

For device builds or distribution, use your own Apple Developer membership.
In `project.yml`, set `DEVELOPMENT_TEAM` and each target's bundle ID to your
registered identifiers. Set
`targets.MandazaWatch.info.properties.WKCompanionAppBundleIdentifier` to your
new iOS bundle ID so the Watch app points to the renamed iOS app. Update the
App Group in the entitlements files and
`MandazaCore/MandazaSettings.swift` to a group registered to your team, and
enable that capability for the app, widgets, Watch app, and tvOS App IDs that
use it. Regenerate with `xcodegen`, then open `Mandaza.xcodeproj` in Xcode,
add your developer account, and select your team under Signing & Capabilities.
Use automatic signing to obtain matching profiles; register physical devices
for development builds. Distribution needs an Apple Distribution certificate
and matching App Store provisioning profiles. Set `teamID` in
`scripts/ExportOptions.plist` to the same team before exporting.

Create your own App Store Connect records for the iOS and standalone tvOS
bundle IDs. Run `scripts/archive.sh` followed by `scripts/export-ipa.sh` for
iOS, or the `-tvos` scripts shown above for Apple TV. Each export must contain
exactly one IPA before uploading.

For API-key uploads, set `APP_STORE_CONNECT_API_KEY_KEY_ID` and
`APP_STORE_CONNECT_API_KEY_ISSUER_ID`, and set `API_PRIVATE_KEYS_DIR` to a
private directory containing `AuthKey_<key-id>.p8`. An optional
`APP_STORE_CONNECT_ENV_FILE` can point to your own shell file that exports
these variables. Alternatively, export `ASC_APPLE_ID` and
`APP_SPECIFIC_PASSWORD` with your Apple ID and an app-specific password.
Keep keys, passwords, and environment files outside this checkout. Then run
`scripts/upload-testflight.sh` (or add `--tvos`). This sends the IPA to
App Store Connect; processing and review happen there.

### Android

Use JDK 21 and Android SDK 36:

```sh
cd android
./gradlew :core:testDebugUnitTest :app:assembleDebug   # phone / tablet
./gradlew :tv:assembleDebug                            # Fire TV / Android TV
```

See [android/README.md](android/README.md) for flavors, version codes and
signed release staging.

### Fire TV and Samsung TV

The non-Apple living-room tracks are independent packages:

- **Fire TV / Android TV:** native Compose module `android/tv`, application ID
  `app.mandaza.tv`. Its mobile-style New / Zen / Tune rails and glow-free
  bounded renderer are running on a physical AFTTI43. See
  [android/FIRE-TV.md](android/FIRE-TV.md).
- **Samsung TV:** offline Tizen widget under `samsung/tizen`, installed on a
  physical UN50TU8000FXZA. It uses a compatibility-safe incremental 1080p
  canvas with glow disabled. See [samsung/RELEASE.md](samsung/RELEASE.md).

These tracks share Mandaza’s visual language but do not share store identities,
signing, or release evidence with the standalone Apple TV app.

The Fire-tablet build is a third independent release track: the native Android
app uses package `app.mandaza.android`, the `amazon` flavor, and version code
`10321`. It omits both the direct updater and Google Play Review, and defaults
music responsiveness off so Zen never prompts for microphone access until that
feature is explicitly enabled. See
[android/AMAZON-RELEASE.md](android/AMAZON-RELEASE.md).

### Apple TV remote and target notes

**Remote:** Play/Pause creates a new pattern, and **Menu** toggles the dock.
When the dock is hidden, **click the touch surface** for a new pattern, just
as you would tap the canvas on iPhone. **Swipe** or press Menu to restore the
dock. A focused full-screen control receives remote events so Menu does not
exit to the TV home screen. A small chip briefly appears at the top when the
dock hides, reminding you that **Menu** restores the controls. Zen clock type
is scaled for 10-foot viewing.

The `MandazaTV` target has its own app entry point, bundle ID, signing profile,
store record, and TV assets while sharing `MandazaCore` with the iOS app.

**Physical Apple TV:** Xcode needs a **registered device** and matching tvOS
**App ID**. The target retains the live App ID's App Group entitlement, while
tvOS preferences remain local to MandazaTV.

## Tangles

Tangles' web game is vendored, not rewritten:

- `scripts/sync-tangles.sh <commit>` copies game-riffs `loop/` (the files its
  `runtime.json` lists, its README and the repository LICENSE) into
  `tangles/source/` and records the commit and checksums in
  `tangles/SOURCE.json`.
- `python3 scripts/export-tangles.py` writes the app copy to
  `android/app/src/main/assets/tangles/`, which Android serves as assets and
  the iOS target bundles as the `tangles` folder. Its header lists every
  change from the web game (no analytics, social cards, desktop eye-tracker
  bridge or web links; a policy that keeps every load on the bundled files;
  Home leads back to Mandaza; no web stamp on saved pictures). `--check`
  rebuilds it and compares with what is committed, along with
  `tangles/PAYLOAD.txt` and the license copies in `LICENSES/` and the Android
  notices.
- `tangles/shell/` holds the two files the app adds: `mandaza-shell.js`
  (hands a saved picture to the share sheet) and `licenses.html`.
- iOS: `Mandaza/TanglesView.swift` serves the folder through its own URL
  scheme, blocks every web address with a content rule, and refits the game
  when the safe area changes (iPhone Duo folds included). Android:
  `TanglesActivity.kt` answers every request from the APK's assets and
  refuses the rest, with network loads blocked and WebView metrics and Safe
  Browsing off. Neither makes a network request.
- In a DEBUG build, `MANDAZA_OPEN_TANGLES=1` opens Tangles at launch
  (`SIMCTL_CHILD_MANDAZA_OPEN_TANGLES=1 xcrun simctl launch …`).

Tangles is not on Apple TV, Apple Watch, Fire TV or Android TV, Wear OS or
Samsung TV.

## Project layout

```
Mandaza/                      iOS/iPadOS app target
  MandazaApp.swift            iOS app entry point
  ContentView.swift           Top-level UI: canvas + control bar + settings + favorites
  ExportService.swift         PHPhotoLibrary save + wallpaper presets
  TanglesView.swift           Tangles, the bonus puzzle: web view, URL scheme, share sheet
  Mandaza.entitlements        App Group: group.com.lukesteuber.mandaza
  Assets.xcassets/            AppIcon, AccentColor, LaunchSplashIOS
  Info.plist                  Generated by xcodegen

MandazaCore/                  Sources shared across Apple targets
  MandazaEngine.swift         Algorithm port: cells, dots, loops, beziers + off-main renderImage
  MandazaCanvas.swift         SwiftUI Canvas + TimelineView animation host
  Palettes.swift              12 palettes, CGColor + SwiftUI Color representations
  MandazaSnapshot.swift       Value-type record of one mandala (used by widgets + favorites)
  MandazaSettings.swift       @Observable, App Group-backed persistence + applyLook(from:)
  ZenClockTypography.swift    Shared zen clock weight → Font.Weight + label mapping
  MandazaImageView.swift      Still-image renderer used by widgets and favorites grid
  TiltProvider.swift          CoreMotion parallax (inert on tvOS / macOS host)

MandazaWidgets/               WidgetKit app extension
  MandazaWidgetsBundle.swift  @main bundle (Home + StandBy)
  MandazaWidgets.swift        StandBy / Home Screen widget definitions
  MandazaProvider.swift       Timeline provider (MainActor-isolated settings reads) + rotation logic
  MandazaWidgetIntent.swift   AppIntent for Edit Widget configuration

MandazaWatch/                 watchOS companion face
  WatchRootView.swift         Live canvas + gestures
  WatchSettingsSheet.swift    On-wrist settings

MandazaTests/                 Unit tests
  EngineTests.swift           Engine determinism + renderImage + palette
  SettingsTests.swift         Settings → engine-config, favorites, typography, applyLook
  SnapshotTests.swift         MandazaSnapshot + EngineConfig Codable round-trip
  TanglesPayloadTests.swift   Tangles path rules, routes and the bundled build

MandazaTV/                    standalone tvOS app target
  MandazaTVApp.swift          tvOS app entry point
  TVContentView.swift         Fullscreen canvas + panels + Zen clock
  Assets.xcassets/            AppIcon.brandassets (tv), AccentColor, LaunchSplashTV
  MandazaTV.entitlements      Existing App Group capability for TV App ID
  Info.plist                  Generated by xcodegen

android/core/                 Kotlin engine, palettes, snapshot models
android/app/                  Android phone/tablet Compose app (Tangles in TanglesActivity.kt;
                              its payload in src/main/assets/tangles/)
android/tv/                   Fire TV / Android TV Compose app
android/wear/                 Experimental Wear OS companion
samsung/tizen/                Samsung Tizen offline widget
tangles/                      Tangles: game-riffs snapshot (source/), app shell files
                              (shell/), SOURCE.json and PAYLOAD.txt provenance

project.yml                   xcodegen spec (authoritative project source)
scripts/
  apply-brand-assets.py       Resize supplied icon + splash into iOS/tvOS catalog slots
  archive.sh / archive-tvos.sh
  stage-android-release.sh    Signed Android APK/AAB staging
  sync-tangles.sh             Copy Tangles from game-riffs at one commit
  export-tangles.py           Build the Tangles payload from tangles/source/
apple/metadata/, screenshots/, play/, android/*/amazon-listing/, samsung/seller-office-assets/
                              Store listing copy and images
docs/                         Privacy policy source
```

## Attribution

The native hexagonal-loop engine adapts Dillon (Dillo)'s MIT-licensed
[Controlled loops on hexagons](https://codepen.io/Dillo/pen/NWPWoYO) and
[Loops on hexagons](https://codepen.io/Dillo/pen/xvXjLZ) source family, extended
in Swift and Kotlin. Its seeded Mash wrapper follows Dillon, Gibson Research
Corporation / Steve Gibson, and Johannes Baagøe. Their notices are retained in
`LICENSES/` and the F-Droid APK; see [third-party notices](THIRD_PARTY_NOTICES.md).

Earlier documentation credited Charlotte Dann's
[Hexagonal Generative Art](https://codepen.io/pouretrebelle/pen/ZBNJmd) and
David Siaw's Hexlife. Those are related artistic references; the verified loop
construction lineage is Dillon's. Truchet tile mathematics dates to Sébastien
Truchet (1704), which does not place modern implementations in the public domain.

## License

MIT. See [LICENSE](LICENSE).

## Status

`project.yml` prepares the iOS app, widgets, and Watch companion as **1.5.0**
with build-number floor **61**; the standalone tvOS target remains **1.3**.
These are source versions, not confirmation of current App Store availability.
The Android flavor versions and codes are listed in [android/README.md](android/README.md).
Fire TV and Samsung TV have separate release tracks. Amazon MandazaTV
`app.mandaza.tv` is recorded as Live at 1.3.1 (20301) in
[android/AMAZON-RELEASE.md](android/AMAZON-RELEASE.md), with its final
store-delivered install and Apps-row banner check still open. Samsung's
remote/lifecycle/long-run and store-signing gates remain open. Wear OS is
experimental, and official F-Droid acceptance is pending.
**Permanent distribution boundary:** the `TV_OS` 1.0 draft under the unified
Mandaza record (`com.lukesteuber.mandaza`) is a redundant abandoned record. Do
not attach, complete, submit, or otherwise revive it. The already-live
MandazaTV record (`com.lukesteuber.mandaza.tv`, Apple ID 6768536771) remains
the only Apple TV product.
The privacy policy is maintained in `docs/index.md` and `docs/privacy.html` and
is published at [mandaza.app/privacy.html](https://mandaza.app/privacy.html).
