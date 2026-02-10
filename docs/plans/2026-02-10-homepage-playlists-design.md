# Homepage & Playlists Feature Design

**Date:** 2026-02-10  
**Status:** Planning  
**Author:** AI Assistant

---

## Overview

This document outlines the design for two major features:
1. **Homepage** - A personalized landing page with recommendations and quick access
2. **Playlists** - Local playlist creation and management

These features will enhance user engagement by providing personalized content discovery and organization capabilities.

---

## Navigation Changes

### Current Structure (4 tabs)
| Tab | Path | Icon |
|-----|------|------|
| Search | `/` | `search_rounded` |
| Favorites | `/favorites` | `favorite_rounded` |
| History | `/history` | `history_rounded` |
| Settings | `/settings` | `settings_rounded` |

### New Structure (5 tabs)
| Tab | Path | Icon | Description |
|-----|------|------|-------------|
| **Home** | `/` | `home_rounded` | Personalized homepage |
| **Search** | `/search` | `search_rounded` | Search (moved from /) |
| **Playlists** | `/playlists` | `queue_music_rounded` | User playlists |
| **Favorites** | `/favorites` | `favorite_rounded` | Favorited tracks |
| **Settings** | `/settings` | `settings_rounded` | App settings |

**Note:** History is removed as a tab but accessible via:
- Settings > View Play History
- Or a "Recently Played" section on the Homepage

---

## Part 1: Homepage Feature

### 1.1 Purpose

Replace the search-focused landing with a personalized homepage that:
- Welcomes users with time-based greeting
- Provides quick resume playback
- Shows personalized recommendations based on listening history
- Surfaces recent activity for quick access
- Enables content discovery

### 1.2 Homepage Sections

```
┌─────────────────────────────────────┐
│  Good evening                       │  <- Greeting (time-based)
│  ─────────────────────────────────  │
│  ┌─────────────────────────────┐   │
│  │ ▶ Resume: Track Name        │   │  <- Resume card (if available)
│  │   Artist • 2:34             │   │
│  └─────────────────────────────┘   │
│                                     │
│  JUMP BACK IN                       │  <- Recent albums (horizontal)
│  ┌───┐ ┌───┐ ┌───┐ ┌───┐          │
│  │   │ │   │ │   │ │   │ →        │
│  └───┘ └───┘ └───┘ └───┘          │
│                                     │
│  YOUR TOP ARTISTS                   │  <- From listening stats
│  ┌───┐ ┌───┐ ┌───┐ ┌───┐          │
│  │ ○ │ │ ○ │ │ ○ │ │ ○ │ →        │
│  └───┘ └───┘ └───┘ └───┘          │
│                                     │
│  RECOMMENDED FOR YOU                │  <- Based on recent plays
│  ┌─────────────────────────────┐   │
│  │ Track 1          Artist     │   │
│  │ Track 2          Artist     │   │
│  │ Track 3          Artist     │   │
│  └─────────────────────────────┘   │
│                                     │
│  RECENTLY PLAYED                    │  <- Last 5 tracks (link to history)
│  ┌─────────────────────────────┐   │
│  │ Track • Artist • 2h ago     │   │
│  └─────────────────────────────┘   │
│                                     │
└─────────────────────────────────────┘
```

### 1.3 Section Details

#### 1.3.1 Greeting Section
```dart
String _getGreeting() {
  final hour = DateTime.now().hour;
  if (hour < 12) return 'Good morning';
  if (hour < 17) return 'Good afternoon';
  if (hour < 21) return 'Good evening';
  return 'Good night';
}
```

#### 1.3.2 Resume Playback Card
- Reuse existing `ResumePlaybackPrompt` logic
- Show inline card instead of overlay banner on homepage
- Tap to resume, X to dismiss

#### 1.3.3 Jump Back In
- Already implemented in `lib/features/library/presentation/widgets/jump_back_in.dart`
- Move/reuse on homepage
- Shows up to 10 recent unique albums

#### 1.3.4 Your Top Artists
- Source: `ListeningStatsService.getStats()` -> `topArtists`
- Display: Circular artist images in horizontal scroll
- Tap: Navigate to `/artist/:id`
- Show top 10 artists by play count

#### 1.3.5 Recommended For You
- Source: `/recommendations/?id={lastPlayedTrackId}`
- Display: Vertical list of 5-10 tracks
- Fallback: If no history, show nothing or generic message
- Cache recommendations for 1 hour

#### 1.3.6 Recently Played
- Source: `historyProvider` (last 5 entries)
- Display: Compact track list with relative timestamps
- "See all" link to full history page

### 1.4 Homepage Providers

```dart
// lib/features/home/presentation/home_providers.dart

/// Greeting text based on time of day
final greetingProvider = Provider<String>((ref) {
  final hour = DateTime.now().hour;
  if (hour < 12) return 'Good morning';
  if (hour < 17) return 'Good afternoon';
  if (hour < 21) return 'Good evening';
  return 'Good night';
});

/// Recommendations based on last played track
final homeRecommendationsProvider = FutureProvider<List<Track>>((ref) async {
  final history = ref.watch(historyProvider);
  if (history.isEmpty) return [];
  
  final lastTrackId = history.first.track.id;
  final datasource = ref.watch(recommendationsDatasourceProvider);
  return datasource.fetchRecommendations(lastTrackId);
});

/// Top artists from listening stats
final topArtistsForHomeProvider = FutureProvider<List<ArtistStat>>((ref) async {
  final statsService = ref.watch(listeningStatsServiceProvider);
  final stats = await statsService.getStats();
  return stats.topArtists.take(10).toList();
});
```

### 1.5 Files to Create/Modify

**New Files:**
- `lib/features/home/presentation/home_page.dart`
- `lib/features/home/presentation/home_providers.dart`
- `lib/features/home/presentation/widgets/greeting_section.dart`
- `lib/features/home/presentation/widgets/resume_card.dart`
- `lib/features/home/presentation/widgets/top_artists_row.dart`
- `lib/features/home/presentation/widgets/recommendations_section.dart`
- `lib/features/home/presentation/widgets/recent_plays_section.dart`

**Modify:**
- `lib/core/router/app_router.dart` - Update routes and nav items
- Move `ResumePlaybackPrompt` from shell to homepage (optional)

---

## Part 2: Playlists Feature

### 2.1 Purpose

Allow users to:
- Create custom playlists
- Add tracks to playlists from anywhere in the app
- Manage playlists (rename, delete, reorder)
- Play entire playlists

### 2.2 Data Model

```dart
// lib/features/playlists/data/playlist.dart

import 'package:hive_flutter/hive_flutter.dart';
import 'package:uuid/uuid.dart';

/// A user-created playlist stored locally.
@HiveType(typeId: 12)
class Playlist extends HiveObject {
  Playlist({
    String? id,
    required this.name,
    this.description,
    List<int>? trackIds,
    DateTime? createdAt,
    DateTime? updatedAt,
  })  : id = id ?? const Uuid().v4(),
        trackIds = trackIds ?? [],
        createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? DateTime.now();

  @HiveField(0)
  final String id;

  @HiveField(1)
  String name;

  @HiveField(2)
  String? description;

  @HiveField(3)
  List<int> trackIds;

  @HiveField(4)
  final DateTime createdAt;

  @HiveField(5)
  DateTime updatedAt;

  int get trackCount => trackIds.length;

  bool containsTrack(int trackId) => trackIds.contains(trackId);

  void addTrack(int trackId) {
    if (!trackIds.contains(trackId)) {
      trackIds.add(trackId);
      updatedAt = DateTime.now();
    }
  }

  void removeTrack(int trackId) {
    trackIds.remove(trackId);
    updatedAt = DateTime.now();
  }

  void reorderTracks(int oldIndex, int newIndex) {
    final trackId = trackIds.removeAt(oldIndex);
    trackIds.insert(newIndex > oldIndex ? newIndex - 1 : newIndex, trackId);
    updatedAt = DateTime.now();
  }
}
```

### 2.3 Storage

```dart
// lib/features/playlists/data/playlist_repository.dart

class PlaylistRepository {
  static const String _boxName = 'playlists';
  
  late Box<Playlist> _box;
  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) return;
    _box = await Hive.openBox<Playlist>(_boxName);
    _initialized = true;
  }

  Future<List<Playlist>> getAll() async {
    await init();
    return _box.values.toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
  }

  Future<Playlist?> getById(String id) async {
    await init();
    return _box.values.where((p) => p.id == id).firstOrNull;
  }

  Future<void> save(Playlist playlist) async {
    await init();
    await _box.put(playlist.id, playlist);
  }

  Future<void> delete(String id) async {
    await init();
    await _box.delete(id);
  }
}
```

### 2.4 UI Components

#### 2.4.1 Playlists Page (`/playlists`)
```
┌─────────────────────────────────────┐
│  Playlists                    [+]   │  <- AppBar with create button
│  ─────────────────────────────────  │
│                                     │
│  ┌─────────────────────────────┐   │
│  │ 🎵  Workout Mix             │   │
│  │     12 tracks • Updated 2d  │   │
│  └─────────────────────────────┘   │
│                                     │
│  ┌─────────────────────────────┐   │
│  │ 🎵  Chill Vibes             │   │
│  │     8 tracks • Updated 1w   │   │
│  └─────────────────────────────┘   │
│                                     │
│  ┌─────────────────────────────┐   │
│  │ 🎵  Road Trip               │   │
│  │     24 tracks • Updated 3w  │   │
│  └─────────────────────────────┘   │
│                                     │
│         ─── or if empty ───         │
│                                     │
│         📋                          │
│         No playlists yet            │
│         Create one to get started   │
│         [Create Playlist]           │
│                                     │
└─────────────────────────────────────┘
```

#### 2.4.2 Playlist Detail Page (`/playlist/:id`)
```
┌─────────────────────────────────────┐
│  ←  Workout Mix              [···]  │  <- Back, overflow menu
│  ─────────────────────────────────  │
│                                     │
│  ┌─────────────────────────────┐   │
│  │      ┌─────────────┐        │   │
│  │      │  Cover Art  │        │   │  <- Mosaic of first 4 tracks
│  │      │  (mosaic)   │        │   │
│  │      └─────────────┘        │   │
│  │                             │   │
│  │      12 tracks • 45 min     │   │
│  │      [▶ Play All] [Shuffle] │   │
│  └─────────────────────────────┘   │
│                                     │
│  ┌─────────────────────────────┐   │
│  │ ≡  Track 1        Artist    │   │  <- Reorderable list
│  │ ≡  Track 2        Artist    │   │
│  │ ≡  Track 3        Artist    │   │
│  │ ≡  Track 4        Artist    │   │
│  └─────────────────────────────┘   │
│                                     │
└─────────────────────────────────────┘
```

#### 2.4.3 Create Playlist Dialog
```dart
showDialog(
  context: context,
  builder: (_) => AlertDialog(
    title: Text('New Playlist'),
    content: TextField(
      decoration: InputDecoration(labelText: 'Playlist name'),
      autofocus: true,
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: Text('Cancel')),
      FilledButton(onPressed: _create, child: Text('Create')),
    ],
  ),
);
```

#### 2.4.4 Add to Playlist Bottom Sheet
Shown when user long-presses a track and selects "Add to playlist":

```
┌─────────────────────────────────────┐
│  Add to playlist                    │
│  ─────────────────────────────────  │
│                                     │
│  [+ Create new playlist]            │
│                                     │
│  ┌─────────────────────────────┐   │
│  │ ✓  Workout Mix              │   │  <- Checkmark if already in
│  │     Chill Vibes             │   │
│  │     Road Trip               │   │
│  └─────────────────────────────┘   │
│                                     │
└─────────────────────────────────────┘
```

### 2.5 Track Context Menu Update

Current menu:
- Play next
- Add to queue

New menu:
- Play next
- Add to queue
- **Add to playlist** (new)
- **Add to favorites** (new, if not already)

### 2.6 Playlist Providers

```dart
// lib/features/playlists/presentation/playlist_providers.dart

final playlistRepositoryProvider = Provider<PlaylistRepository>((ref) {
  return PlaylistRepository();
});

final playlistsProvider = FutureProvider<List<Playlist>>((ref) async {
  final repo = ref.watch(playlistRepositoryProvider);
  return repo.getAll();
});

final playlistByIdProvider = FutureProvider.family<Playlist?, String>((ref, id) async {
  final repo = ref.watch(playlistRepositoryProvider);
  return repo.getById(id);
});

/// Tracks for a playlist (fetched from cache/API as needed)
final playlistTracksProvider = FutureProvider.family<List<Track>, String>((ref, playlistId) async {
  final playlist = await ref.watch(playlistByIdProvider(playlistId).future);
  if (playlist == null) return [];
  
  // Fetch track details for each ID
  // Use cached data from history/favorites if available
  // Otherwise fetch from API
  return _resolveTrackIds(playlist.trackIds);
});
```

### 2.7 Files to Create

**New Files:**
- `lib/features/playlists/data/playlist.dart` - Data model
- `lib/features/playlists/data/playlist_repository.dart` - Storage
- `lib/features/playlists/presentation/playlist_providers.dart` - Riverpod providers
- `lib/features/playlists/presentation/playlists_page.dart` - List page
- `lib/features/playlists/presentation/playlist_detail_page.dart` - Detail page
- `lib/features/playlists/presentation/widgets/playlist_tile.dart`
- `lib/features/playlists/presentation/widgets/create_playlist_dialog.dart`
- `lib/features/playlists/presentation/widgets/add_to_playlist_sheet.dart`
- `lib/features/playlists/presentation/widgets/playlist_cover_mosaic.dart`

**Modify:**
- `lib/main.dart` - Register `PlaylistAdapter`
- `lib/core/router/app_router.dart` - Add playlist routes
- `lib/features/search/presentation/search_page.dart` - Update track context menu
- `lib/features/album/presentation/album_detail_page.dart` - Update track context menu

---

## Part 3: Implementation Order

### Phase 1: Navigation & Scaffolding
1. Update `app_router.dart` with new 5-tab structure
2. Create empty `HomePage` and `PlaylistsPage` placeholders
3. Move search from `/` to `/search`
4. Test navigation works

### Phase 2: Playlists Core
1. Create `Playlist` model and Hive adapter
2. Create `PlaylistRepository`
3. Register adapter in `main.dart`
4. Create `playlist_providers.dart`
5. Build `PlaylistsPage` (list view)

### Phase 3: Playlist Management
1. Create `CreatePlaylistDialog`
2. Create `PlaylistDetailPage`
3. Add reorderable track list
4. Add playlist overflow menu (rename, delete)

### Phase 4: Add to Playlist Integration
1. Create `AddToPlaylistSheet`
2. Update track context menus throughout app
3. Add visual feedback (snackbar confirmations)

### Phase 5: Homepage
1. Create `HomePage` with sections
2. Implement greeting section
3. Move `JumpBackIn` to homepage
4. Create `TopArtistsRow` from stats
5. Create `RecommendationsSection`
6. Create `RecentPlaysSection`

### Phase 6: Polish
1. History access from Settings
2. Empty states for all sections
3. Loading states
4. Error handling
5. Animation polish

---

## Part 4: API Considerations

### Track Resolution for Playlists

Playlists store only `trackIds`. We need to resolve these to full `Track` objects when displaying.

**Strategy:**
1. Check `historyProvider` cache first
2. Check `favoritesProvider` cache
3. For uncached tracks, batch-fetch from API (if endpoint exists)
4. Fallback: Show placeholder with track ID, fetch on-demand

**Potential Issue:** No dedicated "get track by ID" endpoint identified. May need to:
- Store full track JSON in playlist (increases storage)
- Or accept that some tracks may fail to resolve

**Recommendation:** Store track JSON alongside ID for resilience:
```dart
class PlaylistTrack {
  final int trackId;
  final Map<String, dynamic> trackJson; // Cached track data
  final DateTime addedAt;
}
```

---

## Part 5: Testing Checklist

### Homepage
- [ ] Greeting changes based on time
- [ ] Resume card shows when playback state exists
- [ ] Jump Back In shows recent albums
- [ ] Top Artists shows stats-based artists
- [ ] Recommendations load from API
- [ ] Recently Played shows history
- [ ] All sections handle empty state
- [ ] All sections handle loading state
- [ ] Navigation to Search works

### Playlists
- [ ] Create new playlist
- [ ] View playlist list (sorted by updated)
- [ ] Open playlist detail
- [ ] Play all tracks in playlist
- [ ] Shuffle playlist
- [ ] Add track to playlist from context menu
- [ ] Remove track from playlist
- [ ] Reorder tracks in playlist
- [ ] Rename playlist
- [ ] Delete playlist
- [ ] Empty playlist state
- [ ] Playlist persists across app restarts

---

## Appendix: File Structure

```
lib/
├── features/
│   ├── home/
│   │   └── presentation/
│   │       ├── home_page.dart
│   │       ├── home_providers.dart
│   │       └── widgets/
│   │           ├── greeting_section.dart
│   │           ├── resume_card.dart
│   │           ├── top_artists_row.dart
│   │           ├── recommendations_section.dart
│   │           └── recent_plays_section.dart
│   │
│   ├── playlists/
│   │   ├── data/
│   │   │   ├── playlist.dart
│   │   │   └── playlist_repository.dart
│   │   └── presentation/
│   │       ├── playlists_page.dart
│   │       ├── playlist_detail_page.dart
│   │       ├── playlist_providers.dart
│   │       └── widgets/
│   │           ├── playlist_tile.dart
│   │           ├── create_playlist_dialog.dart
│   │           ├── add_to_playlist_sheet.dart
│   │           └── playlist_cover_mosaic.dart
│   │
│   └── ... (existing features)
│
└── core/
    └── router/
        └── app_router.dart (modified)
```

---

## Decision Log

| Decision | Rationale |
|----------|-----------|
| 5 tabs with History removed | History is less frequently accessed; can be in Settings |
| Playlists store track JSON | Ensures tracks can always be displayed even if API changes |
| Homepage as default | Better user engagement than search-first |
| Local-only playlists | No account system; keeps app simple |

---

## Open Questions

1. **Should playlists support album art override?** User can pick custom cover?
2. **Max playlist size?** Unlimited or cap at 500 tracks?
3. **Export/Import playlists?** JSON export for backup?
4. **Smart playlists?** Auto-generated based on criteria (top played, recent, etc.)?

---

*End of Design Document*
