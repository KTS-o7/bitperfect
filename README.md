# BitPerfect

A high-fidelity music streaming app for Android built with Flutter, featuring lossless audio playback, offline downloads, and synced lyrics.

## Features

### Audio Playback
- High-resolution lossless audio support (FLAC, Hi-Res)
- Background playback with notification controls
- Lock screen media controls
- Gapless playback
- Audio quality preference settings

### Music Library
- Search tracks, albums, and artists
- Browse album details with track listings
- Artist pages with discography
- Play history tracking
- Favorites management

### Offline Playback
- Download tracks for offline listening
- Download entire albums with one tap
- Download progress tracking
- Automatic local file playback
- Storage management

### Queue Management
- Play queue with drag-to-reorder
- Shuffle and repeat modes
- Play next / Add to queue
- Queue persistence

### Playlists
- Create and manage playlists
- Add tracks from anywhere in the app
- Playlist artwork

### Lyrics
- Synced lyrics display
- Auto-scroll with playback
- Tap to seek

### Additional Features
- Sleep timer (15/30/45/60 min or end of track)
- Quality badge showing current playback quality
- Mini player with quick controls
- Dark theme

## Screenshots

*Coming soon*

## Tech Stack

- **Framework:** Flutter 3.x / Dart
- **State Management:** Riverpod
- **Routing:** GoRouter
- **Local Storage:** Hive
- **Networking:** Dio
- **Audio:** just_audio + audio_service

## Project Structure

```
lib/
├── core/                    # Shared utilities, constants, services
│   ├── constants/           # App defaults, quality tiers
│   ├── network/             # API client, interceptors
│   ├── audio/               # Audio session management
│   └── utils/               # Image URL builder, formatters
├── features/                # Feature-based modules
│   ├── album/               # Album detail
│   ├── artist/              # Artist detail
│   ├── downloads/           # Offline downloads
│   ├── home/                # Home page
│   ├── library/             # Favorites, History
│   ├── lyrics/              # Synced lyrics
│   ├── player/              # Audio player, queue
│   ├── playlists/           # User playlists
│   ├── search/              # Search
│   ├── settings/            # App settings
│   └── stats/               # Listening statistics
└── shared/                  # Shared widgets
```

## Getting Started

### Prerequisites

- Flutter SDK 3.x
- Android Studio / VS Code
- Android device or emulator (API 21+)

### Installation

1. Clone the repository:
   ```bash
   git clone https://github.com/KTS-o7/bitperfect.git
   cd bitperfect
   ```

2. Install dependencies:
   ```bash
   flutter pub get
   ```

3. Run the app:
   ```bash
   flutter run
   ```

### Building APKs

```bash
# Build split APKs (recommended for smaller size)
flutter build apk --split-per-abi --release

# APKs will be in build/app/outputs/flutter-apk/
# - app-armeabi-v7a-release.apk (32-bit ARM)
# - app-arm64-v8a-release.apk (64-bit ARM, most devices)
# - app-x86_64-release.apk (x86 emulators)
```

## Development

### Running Tests

```bash
flutter test
```

### Code Analysis

```bash
flutter analyze lib/
```

### Code Style

This project follows standard Dart/Flutter conventions:
- Use `flutter analyze` before committing
- Follow conventional commits: `feat:`, `fix:`, `refactor:`, `docs:`

## License

This project is for personal/educational use only.

## Acknowledgments

- Built with [Flutter](https://flutter.dev/)
- Audio powered by [just_audio](https://pub.dev/packages/just_audio)
- Media controls via [audio_service](https://pub.dev/packages/audio_service)
