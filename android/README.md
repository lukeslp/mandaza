# Mandaza for Android and Wear OS

Native Jetpack Compose ports of Mandaza. The phone/tablet app is the supported
Android release. Its art renderer is native Compose; the bundled Tangles
puzzle runs offline in a WebView. No server is required. Experimental Wear OS
source remains in the repository but is outside the release scope.

The phone/tablet application ID is `app.mandaza.android`. Kotlin source keeps
the established `com.lukesteuber.mandaza` namespace, and the experimental Wear
OS application keeps its independent `com.lukesteuber.mandaza.wear` identity.

## Modules

- `core`: deterministic geometry engine, all twelve palettes, snapshot and collection models
- `app`: Android phone/tablet canvas, collections, Zen, parallax, music responsivity, settings, deep links, and PNG export
- `tv`: **MandazaTV for Fire TV / Android TV** (`app.mandaza.tv`, Leanback). See [FIRE-TV.md](FIRE-TV.md).
- `wear`: experimental Wear OS source; not built or distributed as part of the supported release

Android parallax is available in both standard and Zen presentation. There are
no Android lock-screen widgets. The supported Android release focuses on the
phone/tablet app; Home Screen widgets remain follow-up work.

The `direct` flavor checks the public downloads catalog at
`dr.eamer.dev/downloads/catalog.json` once per day
and links to the Mandaza download page when a newer version is available. The
`play` and `amazon` flavors contain no direct updater or network permission and
rely on their stores for updates. Only `play` links Google Play Review.

Every flavor carries the license notices in `app/src/main/assets/licenses/`, and
Tune ends with an Open-source notices sheet that shows them.

The published `fdroid` release has no direct updater, Google Play Review
dependency or Internet permission. Version 1.3.6 (10311) uses the established
direct signer and has now been installed over 1.3.5 on both Pixels without an
uninstall or reset. The separate review-app functional tests and the exact-release
upgrade/launch checks remain distinct evidence. Official F-Droid acceptance is
still pending.

New phone codes must exceed every issued code across direct, Play, Amazon and
F-Droid, including private candidates. The Play flavor is 1.3.10 (10317): 10312 to
10314 are private Amazon candidates and 10315 and 10316 were unreleased Play bundles.
Direct 1.3.11 is 10318 and F-Droid took 10319 (1.3.12) and 10320 (1.3.13), so a new build needs at
least 10322 because the Amazon candidate uses 10321. Check the release
toolkit ledger first. Exact known artifacts can be staged again unchanged. `scripts/stage-android-release.sh` checks the APK
against that ledger before staging. Different store signing keys and lower
version codes can still prevent switching channels in place.

## Build and test

Use JDK 21 and Android SDK 36:

```sh
cd android
export JAVA_HOME=$(/usr/libexec/java_home -v 21)
export ANDROID_HOME="$HOME/Library/Android/sdk"
./gradlew :core:testDebugUnitTest :app:assembleDebug
```

Install on a connected Android phone:

```sh
./gradlew :app:installDebug
```

Build MandazaTV (Fire TV / leanback):

```sh
./gradlew :tv:assembleDebug
# adb install -r tv/build/outputs/apk/debug/tv-debug.apk
```

The physical Fire TV gate currently targets an AFTTI43 at a 1920×1080 Amazon
framebuffer override on its 4K panel. The TV renderer caps logical geometry at
1080p, disables glow and continuous idle pulsing, and stops invalidating the
canvas when its reveal completes. See [FIRE-TV.md](FIRE-TV.md) for current
device evidence and [AMAZON-RELEASE.md](AMAZON-RELEASE.md) for open gates.

Signed release builds read the keystore from four environment variables:
`MANDAZA_ANDROID_STORE_FILE`, `MANDAZA_ANDROID_STORE_PASSWORD`,
`MANDAZA_ANDROID_KEY_ALIAS` and `MANDAZA_ANDROID_KEY_PASSWORD`. Supply them
from your own secret store. Release staging also requires a separate
`android-release-toolkit` checkout with its issued-version ledger. Obtain a
current copy from the maintainer and place it beside this repository, or set
`ANDROID_RELEASE_TOOLKIT=/path/to/android-release-toolkit`. The checkout must
contain the executable `scripts/android-release` and its
`releases/version-codes.json` ledger. It runs directly from the checkout with
Python 3.11+; no package installation is needed. Debug builds and tests do not
require it. Then run the stage script from the repository root:

```sh
scripts/stage-android-release.sh
```

Set `MANDAZA_DISTRIBUTION=play` or `MANDAZA_DISTRIBUTION=amazon` to stage the
corresponding store flavor. Direct uses version code `10318` and version name
`1.3.11`, F-Droid uses `10320` (`1.3.13`), Play uses `10317` (`1.3.10`), and the
Fire-tablet candidate uses `10321` (`1.3.14`). Installed direct copies compare their version name with `catalog.json`, so every direct
rebuild must raise the version name as well as the code. The live Fire TV app remains the
separate `app.mandaza.tv` package at `1.3.1 (20301)`.

Phone release builds (every flavor) run R8 code and resource shrinking with
`proguard-android-optimize.txt`. `app/proguard-rules.pro` explains why no
app-specific keep rules are needed; add a precise one there if the app starts
using reflection, `Class.forName` or resource lookups by name. R8 writes
`app/build/outputs/mapping/<flavor>Release/mapping.txt`; keep it with each
signed release to read obfuscated stack traces. The TV and Wear modules are
separate release tracks and still build without shrinking.

Release signing material and its passwords remain outside the repository.
Google Play login, upload, and submission remain manual.

## License

MIT. See [LICENSE](../LICENSE) and [third-party notices](../THIRD_PARTY_NOTICES.md).
