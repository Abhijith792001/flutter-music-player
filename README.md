# flutter-music-player

An open-source Flutter music streaming application powered by `newpipeextractor_dart`, `just_audio`, `audio_service`, `flutter_riverpod`, and `hive_ce`.

- **App Name**: `Music Player` (configured in `lib/config.dart` and `android/app/src/main/AndroidManifest.xml`; override Dart display name optionally via `--dart-define=APP_NAME=...`)
- **Package / Application ID**: `com.personal.spotify_app`
- **Version**: `1.0.0+1`

> **Disclaimer**: Independent open-source project built for personal and educational use. Not affiliated with, endorsed by, or connected to Spotify AB or YouTube.

---

## Key Features

- **Low-Latency Streaming**: Tuned ExoPlayer buffering (`500ms` initial playback threshold), direct request headers without local proxy overhead, full candidate stream caching, in-flight request deduplication, and tap-down pre-resolving.
- **Offline Downloads**: Chunked byte-range audio downloads (`.m4a`) stored locally with Hive CE metadata, live progress bars, Library **Downloads** filter, and offline-first playback (`AudioSource.file`).
- **Live Search & Step-by-Step Back Navigation**: Real-time text suggestions paired with matching Artists and Songs while typing, plus Android back navigation (`Keyboard -> Search Browse -> Home`).
- **Queue, Play Next & Autoplay (Song Radio)**: Reorderable/dismissible queue, **Play next** / **Add to queue** actions, and continuous **Autoplay** radio powered by related streams when the queue ends.
- **Sleep Timer**: Countdown presets (`5m` to `1h`) and **End of track** mode with smooth volume fade-out and a 1-tap quick cancel control.
- **Your Sound Capsule (Listening Stats)**: Persistent play counts, total listening time, `#1 Top Artist` spotlight, and interactive Top Songs ranking in the Profile screen.
- **Background Playback & UI**: MediaSession notification/lock-screen controls, dynamic album-art palette gradients, edge-to-edge 3-button & gesture navigation support, local playlists CRUD, and YouTube Music playlist import.

---

## Tech Stack & Key Dependencies

| Category | Packages |
| --- | --- |
| Framework | Flutter (`3.41.4` stable), Dart (`^3.11.1`) |
| State Management | `flutter_riverpod` |
| Audio & Background Playback | `just_audio`, `just_audio_background`, `audio_service` |
| Music Stream Extraction | `newpipeextractor_dart` |
| Local Storage | `hive_ce`, `hive_ce_flutter`, `shared_preferences` |
| UI & Visuals | `cached_network_image`, `palette_generator`, `shimmer`, `google_fonts`, `cupertino_icons` |

---

## Project Structure

```text
lib/
├── config.dart                        # App name and audio notification channel constants
├── main.dart                          # Hive boxes, edge-to-edge UI, AudioService, ProviderScope
├── data/                              # Repositories, audio handler, NewPipe music source
│   ├── app_audio_handler.dart
│   ├── downloads_repository.dart
│   ├── liked_songs_repository.dart
│   ├── listening_stats_repository.dart
│   ├── music_source.dart
│   ├── newpipe_source.dart
│   ├── playlists_repository.dart
│   ├── recents_repository.dart
│   ├── search_history_repository.dart
│   └── session_repository.dart
├── models/                            # Data models (Track, LocalPlaylist)
├── providers/                         # Riverpod providers (player, downloads, stats, search, library, profile)
│   ├── downloads_provider.dart
│   ├── library_provider.dart
│   ├── liked_songs_provider.dart
│   ├── music_source_provider.dart
│   ├── player_provider.dart
│   ├── profile_provider.dart
│   ├── search_provider.dart
│   └── stats_provider.dart
└── ui/
    ├── screens/                       # Home, Search, Library, Downloads, Playlist, Artist, Queue, Player, Profile
    ├── theme/                         # Dark theme & color palette
    └── widgets/                       # MiniPlayer, TrackTile, HeartButton, Playlist sheets, Shimmer lists
```

---

## Build Configuration & Toolchain

- **Flutter SDK**: `3.41.4` (`stable` channel)
- **Dart SDK**: `^3.11.1`
- **Gradle**: `8.14` (`android/gradle/wrapper/gradle-wrapper.properties`)
- **Android Gradle Plugin (AGP)**: `8.11.1` (`android/settings.gradle.kts`)
- **Kotlin**: `2.2.20` (`android/settings.gradle.kts`)
- **Java Compatibility**: Java `17` with `coreLibraryDesugaring` (`com.android.tools:desugar_jdk_libs:2.1.4`)
- **Gradle JVM Options** (`android/gradle.properties`): `-Xmx8G -XX:MaxMetaspaceSize=4G -XX:ReservedCodeCacheSize=512m`, `android.useAndroidX=true`, `kotlin.incremental=false`
- **R8 / ProGuard** (`android/app/proguard-rules.pro`): Preserves Rhino JS (`org.mozilla.javascript.**`), NewPipeExtractor (`org.schabi.newpipe.**`, `com.ottomancoder.newpipeextractor_dart.**`), `just_audio` / `audio_service` (`com.ryanheise.**`), and AndroidX Media/Media3 classes (`androidx.media.**`, `androidx.media3.**`).
- **Release Signing** (`android/app/build.gradle.kts`): Release builds currently use `signingConfigs.getByName("debug")` so release APKs install directly for local testing. Configure a release keystore before Play Store or public distribution.

---

## Getting Started

1. Install dependencies:
   ```bash
   flutter pub get
   ```
2. Run in debug or release mode on a connected device or emulator:
   ```bash
   flutter run
   flutter run --release
   ```
3. Run static analysis and unit tests:
   ```bash
   dart analyze
   flutter test
   ```

---

## Build Methods (Android)

### 1. Maximum Size-Optimized Single-ABI Release APK (`arm64-v8a` only)
Builds the smallest release APK for modern 64-bit Android devices with Dart obfuscation and stripped debug symbols:

```bash
flutter build apk --release --target-platform android-arm64 --obfuscate --split-debug-info=build/app/outputs/symbols
```

Output: `build/app/outputs/flutter-apk/app-release.apk`

### 2. Split-per-ABI Release APKs (Multi-Device Distribution)
Builds separate optimized release APKs per CPU architecture (`armeabi-v7a`, `arm64-v8a`, `x86_64`) with split version codes (`1001`, `2001`, `4001`):

```bash
flutter build apk --release --split-per-abi
```

Generated outputs in `build/app/outputs/flutter-apk/`:
- `app-arm64-v8a-release.apk` (modern 64-bit Android devices)
- `app-armeabi-v7a-release.apk` (older 32-bit ARM devices)
- `app-x86_64-release.apk` (x86_64 emulators/devices)

### 3. Standard Single-ABI Release APK (`arm64-v8a`)
```bash
flutter build apk --release --target-platform android-arm64
```

Output: `build/app/outputs/flutter-apk/app-release.apk`

### 4. Universal (Fat) Release APK
Builds one APK containing all ABIs (`armeabi-v7a`, `arm64-v8a`, `x86_64`):

```bash
flutter build apk --release
```

Output: `build/app/outputs/flutter-apk/app-release.apk`

### 5. Debug APK
Builds an unoptimized debug APK for testing:

```bash
flutter build apk --debug
```

Output: `build/app/outputs/flutter-apk/app-debug.apk`

### 6. Android App Bundle (`.aab`, for Play Store)
*(Note: Configure a proper release signing key in `android/app/build.gradle.kts` before publishing.)*

```bash
flutter build appbundle --release
```

Output: `build/app/outputs/bundle/release/app-release.aab`

---

## Android Permissions

Configured in `android/app/src/main/AndroidManifest.xml`:
- `INTERNET` — audio streaming and metadata extraction
- `WAKE_LOCK` — continuous background playback
- `FOREGROUND_SERVICE` & `FOREGROUND_SERVICE_MEDIA_PLAYBACK` — media notification & service
- `POST_NOTIFICATIONS` — playback controls notification on Android 13+

---

## License

Licensed under the [MIT License](LICENSE).
