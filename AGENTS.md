# Project Memory & Agent Guidelines (`flutter-music-player`)

This file captures the project architecture, implemented features, conventions, and build/test commands so any new coding session (on any machine after `git pull`) has full context immediately.

## 1. Branding & Open-Source Conventions
- **Public App Name**: `Music Player` (`lib/config.dart` -> `kAppName`, `android/app/src/main/AndroidManifest.xml` -> `android:label`).
- **Custom Display Name Override**: `kAppName` supports `--dart-define=APP_NAME=...` for personal Dart-side display overrides (note: `android:label` in `AndroidManifest.xml` remains `Music Player` unless changed in Android manifest/Gradle).
- **Application ID / Namespace**: `com.personal.spotify_app` (`android/app/build.gradle.kts`).
- **License**: MIT (`LICENSE`). Keep the repository independent of Spotify/YouTube trademarks.

## 2. Tech Stack & Toolchain
- **Flutter SDK**: `3.41.4` (`stable`), **Dart SDK**: `^3.11.1`
- **Android Build**: Gradle `8.14`, AGP `8.11.1`, Kotlin `2.2.20`, Java `17` with `coreLibraryDesugaring` (`desugar_jdk_libs:2.1.4`).
- **Release Signing & R8**: `android/app/build.gradle.kts` currently signs `release` with the debug keystore for local testing and uses `android/app/proguard-rules.pro` to preserve Rhino JS, NewPipeExtractor, `just_audio`, `audio_service`, and Media3 classes.
- **Key Packages**: `flutter_riverpod`, `just_audio`, `just_audio_background`, `audio_service`, `newpipeextractor_dart`, `hive_ce`, `hive_ce_flutter`, `shared_preferences`, `cached_network_image`, `palette_generator`, `shimmer`, `google_fonts`.

## 3. Architecture & Persistence
- **Audio & MediaSession** (`lib/data/app_audio_handler.dart`):
  - `AudioPlayer` configured with `useProxyForRequestHeaders: false` and low-latency `AndroidLoadControl` (`minBufferDuration: 15s`, `maxBufferDuration: 45s`, `bufferForPlaybackDuration: 500ms`, `bufferForPlaybackAfterRebufferDuration: 1200ms`, `prioritizeTimeOverSizeThresholds: true`).
- **Stream Extraction** (`lib/data/music_source.dart`, `lib/data/newpipe_source.dart`):
  - Uses `VideoExtractor.getStream` via `resolveAudioCandidates()` to cache all ordered stream candidates per track, avoiding duplicate extraction on fallback.
  - Uses `VideoExtractor.getRelatedStreams` via `getRelatedTracks()` for continuous Autoplay ("Song Radio").
- **Hive CE Boxes** (all opened in `lib/main.dart`):
  - `liked_songs` (`LikedSongsRepository`)
  - `local_playlists` (`PlaylistsRepository`)
  - `recently_played` (`RecentsRepository`, max 24 entries)
  - `search_history` (`SearchHistoryRepository`)
  - `downloaded_tracks` (`DownloadsRepository` — metadata + `.m4a` files in `downloads/` beside Hive box)
  - `listening_stats` (`ListeningStatsRepository` — cumulative plays, listening duration, top tracks/artists)
- **SharedPreferences** (`lib/data/session_repository.dart`, `lib/providers/profile_provider.dart`):
  - Persists last track metadata, playback position, `shuffleEnabled`, `repeatMode`, `autoplayEnabled` (default `true`), and user profile display name.
  - Ephemeral `googlevideo.com` stream URLs are never persisted to disk.

## 4. Implemented Features & Important Patterns
- **Low-Latency Playback** (`lib/providers/player_provider.dart`, `lib/ui/widgets/track_tile.dart`):
  - Checks `DownloadsRepository.getLocalFilePath` first for instant offline `AudioSource.file` playback.
  - Deduplicates in-flight stream resolves (`_inFlightResolves`), caches candidate URLs (`_streamCache`, max 60 entries, 2h TTL), pre-resolves on `TrackTile.onTapDown`, warms restored session track + next 2 upcoming tracks (`_maxConcurrentPreResolves = 2`), and never wipes the full cache on single-track error.
- **Offline Downloads** (`lib/providers/downloads_provider.dart`, `lib/ui/screens/downloads_screen.dart`):
  - Downloads audio via `1 MB` chunked HTTP `Range` requests with `HEAD` content-length probing and `HttpClient.userAgent` set from `streamHeaders`.
  - Visible in Library (`Downloads` filter chip + tile), `DownloadsScreen` (live progress bars + error banner), `TrackTile`, `FullPlayerScreen` bottom bar, `PlaylistScreen`, `LikedSongsScreen`, and track options sheets.
- **Sleep Timer** (`lib/providers/player_provider.dart`, `lib/ui/screens/full_player_screen.dart`):
  - Countdown presets (`5m`–`1h`) with smooth ~2s fade-out + **End of track** mode.
  - Sheet displays **Turn off timer** at the top when active; player bottom bar includes a 1-tap `×` cancel button next to the active timer pill.
- **Your Sound Capsule** (`lib/providers/stats_provider.dart`, `lib/ui/screens/profile_screen.dart`):
  - `PlayerNotifier` flushes forward playback deltas (`<= 5s` per tick) every `10s` / on pause / track switch / dispose.
- **Queue, Play Next & Autoplay** (`lib/ui/screens/queue_screen.dart`, `lib/ui/widgets/playlist_sheets.dart`):
  - Track options sheet provides **Play next** and **Add to queue**.
  - When queue ends (with `autoplayEnabled: true` and `sleepTimerEndOfTrack: false`), `PlayerNotifier` appends prefetched related tracks and plays under `sourceLabel: 'Song Radio'`.
- **Live Search & Step-by-Step Back Navigation** (`lib/providers/search_provider.dart`, `lib/ui/screens/search_screen.dart`, `lib/ui/screens/main_shell.dart`):
  - Typing fetches text suggestions and live Artists/Songs results in parallel without blocking each other.
  - `MainShell` uses `PopScope` for predictable Android back stepping: `Keyboard -> Exit Active Search -> Home Tab -> System Exit`.
- **3-Button Android Navigation Compatibility** (`lib/main.dart`, screens, sheets):
  - `SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge)` with transparent nav bar.
  - Always use `SafeArea(..., maintainBottomViewPadding: true)` on bottom bars/overlays (`MiniPlayer`, `QueueScreen`, `FullPlayerScreen`) and `isScrollControlled: true` + `useSafeArea: true` + `SingleChildScrollView` inside `showModalBottomSheet`.

## 5. Verification & Build Commands
- Static analysis: `dart analyze`
- Unit tests: `flutter test` (`test/widget_test.dart` — 6 tests)
- Personal single-ABI optimized APK (`arm64-v8a` with obfuscation & split symbols):
  ```bash
  flutter build apk --release --target-platform android-arm64 --obfuscate --split-debug-info=build/app/outputs/symbols
  ```
- Multi-device split-per-ABI release APKs:
  ```bash
  flutter build apk --release --split-per-abi
  ```
