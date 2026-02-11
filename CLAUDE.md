# BitPerfect - Project Reference

> Reference document for Claude/AI assistants working on this codebase.

## Project Overview

**BitPerfect** is a Flutter/Dart music streaming application with high-fidelity audio playback, featuring:
- Music search, albums, artists, playlists
- Synced lyrics display
- Queue management with shuffle/repeat
- Favorites and play history
- Sleep timer
- Quality preference settings (lossless/hi-res support)

## Tech Stack

- **Framework:** Flutter 3.x / Dart
- **State Management:** Riverpod (flutter_riverpod)
- **Routing:** GoRouter
- **Local Storage:** Hive
- **Networking:** Dio with custom interceptors
- **Audio:** just_audio with audio_session

## Project Structure

```
lib/
├── core/                    # Shared utilities, constants, services
│   ├── constants/           # AppDefaults, QualityTiers
│   ├── network/             # API client, interceptors
│   ├── audio/               # AudioSessionManager
│   └── utils/               # Image URL builder, formatters
├── features/                # Feature-based modules
│   ├── album/               # Album detail page & providers
│   ├── artist/              # Artist detail page & providers
│   ├── home/                # Home page with personalized content
│   ├── library/             # Favorites, History pages
│   ├── lyrics/              # Synced lyrics display
│   ├── player/              # Audio player, queue, now playing
│   ├── playlists/           # User playlists
│   ├── search/              # Search functionality
│   ├── settings/            # App settings
│   └── stats/               # Listening statistics
├── shared/                  # Shared widgets
└── main.dart                # App entry point
```

## Key Files

| File | Purpose |
|------|---------|
| `lib/core/constants/app_defaults.dart` | Centralized magic numbers & defaults |
| `lib/features/player/presentation/audio_player_provider.dart` | Main player state & queue management |
| `lib/core/routing/app_router.dart` | GoRouter configuration & deep links |
| `lib/features/library/presentation/favorites_providers.dart` | Favorites state with persistence |
| `lib/features/library/presentation/history_providers.dart` | Play history state |

## Coding Patterns

### State Management (Riverpod)
```dart
// StateNotifier for complex state
class FavoritesNotifier extends StateNotifier<FavoritesState> {
  Future<bool> toggle(Track track) async { ... }
  Future<void> refresh() async { ... }
}

// Provider definition
final favoritesProvider = StateNotifierProvider<FavoritesNotifier, FavoritesState>(...);
```

### Error Handling
- All async operations wrapped in try/catch
- User feedback via SnackBar for failures
- Debug logging: `debugPrint('[BitPerfect] ...')`
- No silent catch blocks

### UI Patterns
- `RefreshIndicator` on list pages for pull-to-refresh
- `Semantics` widgets for accessibility
- `HapticFeedback` on interactive elements
- `InkWell` (not GestureDetector) for ripple effects
- Confirmation dialogs for destructive actions

## Testing

```bash
flutter analyze lib/    # Should show: No issues found!
flutter test            # Should pass: 12 tests
```

## Quality Status (as of Feb 2026)

- **Static Analysis:** 0 issues
- **Tests:** 12/12 passing
- **Known Bugs:** 0

### Recent Improvements
1. Comprehensive error handling across all providers
2. Request timeouts & cancellation for network calls
3. Type safety (no dynamic types)
4. UX polish: loading states, confirmations, accessibility
5. Centralized constants in `AppDefaults`

## Common Tasks

### Adding a new feature page
1. Create feature folder under `lib/features/`
2. Add domain models, data layer, presentation
3. Register route in `app_router.dart`
4. Add providers as needed

### Debugging audio issues
- Check `AudioSessionManager` for interruption handling
- Player state in `playerStateProvider`
- Queue state in `queueProvider`

### Adding error handling
```dart
try {
  final result = await someAsyncOperation();
  // handle success
} catch (e) {
  debugPrint('[BitPerfect] Operation failed: $e');
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Failed to...'), behavior: SnackBarBehavior.floating),
    );
  }
}
```

## Git Workflow

- Commits follow conventional commits: `fix:`, `feat:`, `refactor:`
- Run `flutter analyze` and `flutter test` before committing
- Branch: `main`

## Documentation

- Implementation plans: `docs/plans/`
- This file: Project reference for AI assistants
