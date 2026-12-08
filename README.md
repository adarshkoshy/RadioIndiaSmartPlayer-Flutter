# Radio India Smart Player — Flutter port

A complete Flutter rewrite of the native Android app
[`RadioIndiaSmartPlayer`](https://github.com/adarshkoshy/RadioIndiaSmartPlayer)
(`in.radioindia.smartplayer`), keeping every feature of the v3.x native app:
hidden-WebView catalog extraction (with AES-256-CFB decrypt), native
background playback with notification / lock-screen controls, favourites,
regions, FM capability, equalizer, sleep timer, stream-quality readout and
station transfer.

- **Package:** `in.radioindia.smartplayer`
- **Version:** 3.4.0 (17)
- **Status:** Release APK built and verified (`apksigner` clean, release key)
  with Flutter 3.50.2 / AGP 9.3.1. `dart analyze` — 0 errors, 0 warnings.

## Features (all ported)

| Native (Kotlin) | Flutter port |
| --- | --- |
| Hidden WebView + JS catalog scraper | `lib/catalog/` (flutter_inappwebview, offscreen) |
| AES-256-CFB catalog decrypt | `lib/catalog/web_catalog_parser.dart` (pointycastle) |
| Room station database | `lib/data/station_db.dart` (sqflite) |
| Foreground `RadioPlaybackService` | `lib/player/radio_player.dart` (just_audio + audio_service) |
| OnlineRadioFM hidden host | `lib/player/online_radio_host.dart` |
| Equalizer / sound boost | `lib/ui/equalizer_sheet.dart` + real device EQ in `lib/player/radio_player.dart` |
| FM detection / system handoff | `lib/fm/fm_capability.dart` + the channel in `android/.../MainActivity.kt` |
| Favourites, regions, discover, FM | `lib/ui/screens/` |
| Station transfer (import/export) | `lib/transfer/station_transfer.dart` |
| One-tap retry, sleep timer, stream quality | `lib/player/` + `lib/state/app_state.dart` |

The Tune sheet drives the **real device audio-session effects**:
`AndroidEqualizer` (android.media.audiofx.Equalizer) and
`AndroidLoudnessEnhancer` attached to just_audio's audio pipeline. The band
count and center frequencies are read from the hardware at init, so the
sliders match whatever the device actually exposes. Bass boost and stereo
width have no public Flutter/AndroidX equivalent, so those levels persist
under the exact same SharedPreferences keys as the native app and re-apply
if you switch back to it.

## Build

Requires Flutter (stable) with the Android SDK.

```bash
flutter pub get
flutter create .        # one-time: restores the Gradle wrapper + platform scaffolding
flutter build apk --release
```

If Gradle warns about a missing NDK, install it through Android Studio's SDK
Manager; the `jni` glue used by the official Android plugins needs it.

### CI — automatic APK builds

Every push to `main` and every `v*` tag runs the
[Build Android APK workflow](.github/workflows/build.yml). The finished APK
is attached to the run under **Actions → Build Android APK → Artifacts**;
tag builds also publish a GitHub Release with the APK.

CI builds are signed with the release key when the four repository secrets
are configured (`ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`,
`ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`); otherwise they fall back to
debug signing, which is fine for side-loading and testing.

### Release signing

Signing reads from `android/keystore.properties` (gitignored — see the
template below); without it the release build falls back to debug signing so
the project still builds out of the box.

```properties
storeFile=../path/to/radioindia-release.keystore
keyAlias=risp
storePassword=********
keyPassword=********
```

### A note on Kotlin package names

The application id starts with `in` — a hard keyword in Kotlin 2.x. The
Kotlin sources under
`android/app/src/main/kotlin/` declare the package as `` `in`.radioindia.smartplayer ``
(backticked), which is required for K2 to compile.

## Porting notes

See [docs/PORTING-NOTES.md](docs/PORTING-NOTES.md) for the full
native-file → Dart-file mapping and the key decisions (runApp-first
bootstrap, audio_service hosting, sqflite schema parity with Room).
