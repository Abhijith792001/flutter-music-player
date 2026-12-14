# spotify_app

A Flutter music streaming application powered by `newpipeextractor_dart`, `just_audio`, `audio_service`, `flutter_riverpod`, and `hive_ce`.

- **Package / Application ID**: `com.personal.spotify_app`
- **Version**: `1.0.0+1`
- **App Name**: `Spotify` (configured in `lib/config.dart` and `android/app/src/main/AndroidManifest.xml`)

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
├── config.dart                 # App name and audio notification channel constants
├── main.dart                   # Hive initialization, AudioService setup, ProviderScope entry
├── data/                       # Repositories, audio handler, NewPipe music source
│   ├── app_audio_handler.dart
│   ├── liked_songs_repository.dart
│   ├── music_source.dart
│   ├── newpipe_source.dart
│   ├── playlists_repository.dart
│   ├── recents_repository.dart
│   ├── search_history_repository.dart
│   └── session_repository.dart
├── models/                     # Data models (Track, LocalPlaylist)
├── providers/                  # Riverpod providers (player, library, search, profile, etc.)
└── ui/
    ├── screens/                # Home, Search, Library, Playlist, Artist, Queue, Player, Profile
    ├── theme/                  # Dark theme & color palette
    └── widgets/                # MiniPlayer, TrackTile, HeartButton, Shimmer lists, etc.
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
2. Run in debug mode on a connected device or emulator:
   ```bash
   flutter run
   ```

---

## Build Methods (Android)

### 1. Split-per-ABI Release APKs (Latest / Recommended for Size)
Builds separate optimized release APKs per CPU architecture (`armeabi-v7a`, `arm64-v8a`, `x86_64`) with split version codes (`1001`, `2001`, `4001`):

```bash
flutter build apk --release --split-per-abi
```

Generated outputs in `build/app/outputs/flutter-apk/`:
- `app-arm64-v8a-release.apk` (modern 64-bit Android devices)
- `app-armeabi-v7a-release.apk` (older 32-bit ARM devices)
- `app-x86_64-release.apk` (x86_64 emulators/devices)

### 2. Single-ABI Release APK (`arm64-v8a` only)
Builds a release APK targeting only 64-bit ARM devices:

```bash
flutter build apk --release --target-platform android-arm64
```

Output: `build/app/outputs/flutter-apk/app-release.apk`

### 3. Universal (Fat) Release APK
Builds one APK containing all ABIs (`armeabi-v7a`, `arm64-v8a`, `x86_64`):

```bash
flutter build apk --release
```

Output: `build/app/outputs/flutter-apk/app-release.apk`

### 4. Debug APK
Builds an unoptimized debug APK for testing:

```bash
flutter build apk --debug
```

Output: `build/app/outputs/flutter-apk/app-debug.apk`

### 5. Android App Bundle (`.aab`, for Play Store)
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
