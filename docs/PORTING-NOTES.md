# Porting notes — native Kotlin → Flutter

This is the record of how the native Android app (Java/Kotlin, WebView +
`RadioPlaybackService`) was ported to Flutter, and what to watch out for.

## Mapping

Every native component has a direct counterpart:

| Native file | Flutter file |
| --- | --- |
| `MainActivity.kt` (hidden WebView wiring) | `lib/catalog/web_catalog.dart` |
| `RadioPlaybackService.kt` | `lib/player/radio_player.dart` |
| `StationRepository` / Room | `lib/data/station_db.dart` (sqflite) |
| `OnlineRadioFM` host | `lib/player/online_radio_host.dart` |
| Catalog JS bridge + AES decrypt | `lib/catalog/web_catalog_parser.dart` |
| Equalizer prefs | `lib/ui/equalizer_sheet.dart` + `lib/data/app_prefs.dart` |
| FM capability | `lib/fm/fm_capability.dart` + `MainActivity.kt` channel |
| Transfer (import/export) | `lib/transfer/station_transfer.dart` |

## Key decisions

1. **runApp first, plugins guarded.** `main()` calls `runApp` immediately;
   prefs / DB / player init asynchronously inside AppState, each guarded, so
   a failing plugin shows an error card instead of a black screen. This was
   the root cause of the v3.0 native black-screen reports.

2. **audio_service hosts the player.** `RadioPlayer` extends
   `BaseAudioHandler` and is registered through `AudioService.init` in
   `main.dart`, with the `AudioService` / `MediaButtonReceiver` entries
   declared in the manifest — that is what gives background playback,
   notification and lock-screen controls (the port of the Kotlin foreground
   service).

3. **Real audio effects, not just persisted settings.** The just_audio
   pipeline carries `AndroidEqualizer` + `AndroidLoudnessEnhancer`
   (`android.media.audiofx`), so the Tune sheet's sliders drive the device's
   actual audio-session effects; band layout is read from the hardware at
   init. Bass boost / stereo width levels persist under the native app's
   SharedPreferences keys and re-apply if the app moves back to native.

4. **Schema parity with Room.** The sqflite database keeps the same table,
   column and index names as the Room `StationDatabase` (schema v3) and the
   same db file name, so an install-over of the native app retains every
   favourite and all listening history.

5. **Kotlin `in` keyword.** The application id `in.radioindia.smartplayer`
   starts with a Kotlin hard keyword; all Kotlin package declarations are
   backticked for K2.

6. **Launcher icon as vectors.** The adaptive launcher icon is drawn as
   vector drawables (amber broadcast mast on the warm dark canvas, matching
   the app theme) so the repo stays text-only.
