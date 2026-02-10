# Personalization Features Design

**Date:** 2026-02-09  
**Goal:** Add listening insights (stats) and convenience features without accounts  
**Scope:** All data stored locally on device

---

## Features Overview

### Insights (Stats)
- Total listening time, tracks played, completion rate
- Top artists, tracks, albums (all-time and by period)
- Listening streaks (consecutive days)
- Time-based patterns (weekly breakdown, hourly distribution)
- Period comparisons (this week vs last week, this month vs last month)

### Convenience
- Persist shuffle/repeat mode between sessions
- Recent searches (last 20, quick re-access)
- "Jump Back In" row (recently played albums/artists)
- Resume playback (restore last track + position on app start)

---

## Data Layer

### New Hive Box: `listening_stats`

Raw listening records stored forever (with manual clear option).

```dart
@HiveType(typeId: 10)
class ListeningRecord extends HiveObject {
  @HiveField(0)
  final int trackId;
  
  @HiveField(1)
  final String trackTitle;
  
  @HiveField(2)
  final int artistId;
  
  @HiveField(3)
  final String artistName;
  
  @HiveField(4)
  final int? albumId;
  
  @HiveField(5)
  final String? albumTitle;
  
  @HiveField(6)
  final int durationSeconds; // track's full duration
  
  @HiveField(7)
  final int listenedSeconds; // how much was actually played
  
  @HiveField(8)
  final bool completedFully; // listened >= 90% of duration
  
  @HiveField(9)
  final DateTime timestamp;
}
```

**Storage estimate:** ~150 bytes/record × 20 plays/day × 365 days = ~1MB/year

### Tracking Logic

A `ListeningRecord` is saved when:
1. Track changes (skip or natural end)
2. App goes to background
3. Playback stops (not pause - only when changing/stopping)

Completion threshold: `listenedSeconds >= (durationSeconds * 0.9)`

### SharedPreferences Additions

```dart
// Playback settings
static const String _shuffleEnabledKey = 'shuffle_enabled';
static const String _repeatModeKey = 'repeat_mode'; // "off" | "all" | "one"

// Resume playback
static const String _lastTrackIdKey = 'last_track_id';
static const String _lastPositionMsKey = 'last_position_ms';
static const String _lastQueueKey = 'last_queue'; // JSON array of track IDs
static const String _lastQueueIndexKey = 'last_queue_index';

// Recent searches
static const String _recentSearchesKey = 'recent_searches'; // JSON array, max 20
```

---

## Stats Models

```dart
class ListeningStats {
  // All-time totals
  final Duration totalListeningTime;
  final int totalTracksPlayed;
  final int totalCompletedTracks;
  
  // Top items
  final List<ArtistStat> topArtists;
  final List<TrackStat> topTracks;
  final List<AlbumStat> topAlbums;
  
  // Streaks
  final int currentStreakDays;
  final DateTime? currentStreakStart;
  final int longestStreakDays;
  
  // Time patterns
  final Map<int, Duration> weekdayDistribution; // 1-7 (Mon-Sun)
  final Map<int, Duration> hourlyDistribution;  // 0-23
  
  // Period comparisons
  final Duration thisWeekTime;
  final Duration lastWeekTime;
  final Duration thisMonthTime;
  final Duration lastMonthTime;
}

class ArtistStat {
  final int artistId;
  final String name;
  final int playCount;
  final Duration listenTime;
}

class TrackStat {
  final int trackId;
  final String title;
  final String artistName;
  final int? albumId;
  final int playCount;
  final Duration listenTime;
}

class AlbumStat {
  final int albumId;
  final String title;
  final String artistName;
  final int playCount;
  final Duration listenTime;
}
```

---

## Stats Computation Service

```dart
class ListeningStatsService {
  final ListeningStatsRepository _repository;
  
  // Cached results (invalidated on new record)
  ListeningStats? _cachedStats;
  DateTime? _cacheTime;
  static const _cacheDuration = Duration(minutes: 5);
  
  Future<ListeningStats> getOverallStats();
  Future<List<ArtistStat>> getTopArtists({int limit = 10, DateTime? since});
  Future<List<TrackStat>> getTopTracks({int limit = 10, DateTime? since});
  Future<List<AlbumStat>> getTopAlbums({int limit = 10, DateTime? since});
  Future<Duration> getListeningTimeForPeriod(DateTime start, DateTime end);
  Future<int> calculateStreak();
  
  void invalidateCache();
}
```

---

## UI Components

### Settings Page - Stats Section

Location: Between "Appearance" and "Cache" sections

```
┌─────────────────────────────────────────┐
│ YOUR STATS                              │
├─────────────────────────────────────────┤
│ Total Listening Time         47h 23m    │
│ Tracks Played                   1,284   │
│ Listening Streak              12 days   │
├─────────────────────────────────────────┤
│ This week              +2h 15m vs last  │
│ ████████████░░░░ 8h 42m                 │
├─────────────────────────────────────────┤
│ Top Artists                          >  │
│ [img] Artist Name · 142 plays           │
│ [img] Artist Name · 98 plays            │
│ [img] Artist Name · 76 plays            │
├─────────────────────────────────────────┤
│ Top Tracks                           >  │
│ [img] Track Name · 52 plays             │
│ [img] Track Name · 41 plays             │
│ [img] Track Name · 38 plays             │
├─────────────────────────────────────────┤
│ When You Listen               [expand]  │
│ Peak listening: 8-10pm                  │
│ Most active: Saturday                   │
├─────────────────────────────────────────┤
│ [Clear All Stats]                       │
└─────────────────────────────────────────┘
```

### Search Page - Recent Searches

Shown when search field focused with empty query:

```
┌─────────────────────────────────────────┐
│ RECENT SEARCHES                 [Clear] │
├─────────────────────────────────────────┤
│ pink floyd                          ×   │
│ dark side of the moon               ×   │
│ radiohead                           ×   │
└─────────────────────────────────────────┘
```

- Tap search to re-run
- Tap × to remove individual
- "Clear" removes all

### Library Page - Jump Back In

Horizontal scroll row at top of Library page:

```
┌─────────────────────────────────────────┐
│ JUMP BACK IN                            │
│ ┌──────┐ ┌──────┐ ┌──────┐ ┌──────┐    │
│ │ art  │ │ art  │ │ art  │ │ art  │ ←→ │
│ └──────┘ └──────┘ └──────┘ └──────┘    │
│  Album    Artist   Album    Album       │
└─────────────────────────────────────────┘
```

- Shows recently played albums and artists (deduplicated)
- Tapping navigates to album/artist detail page
- Max 10 items

### Resume Playback

On app start, if there's a saved playback state:
- Restore queue and track (paused state, not auto-play)
- Show snackbar: "Resumed where you left off"

---

## File Structure

### New Files

```
lib/features/stats/
├── data/
│   ├── listening_record.dart          # Hive model
│   ├── listening_record.g.dart        # Generated adapter
│   └── listening_stats_repository.dart # CRUD operations
├── domain/
│   ├── listening_stats.dart           # Stats models
│   └── listening_stats_service.dart   # Computation logic
└── presentation/
    ├── stats_providers.dart           # Riverpod providers
    └── widgets/
        ├── stats_section.dart         # Main stats widget
        ├── top_artists_list.dart      # Expandable artists
        ├── top_tracks_list.dart       # Expandable tracks
        └── listening_patterns.dart    # Time distribution charts

lib/features/search/
├── data/
│   └── recent_searches_repository.dart # New file
└── presentation/
    └── widgets/
        └── recent_searches.dart        # New file

lib/features/library/
└── presentation/
    └── widgets/
        └── jump_back_in.dart           # New file
```

### Modified Files

```
lib/main.dart
  - Register ListeningRecordAdapter
  - Open listening_stats box

lib/core/storage/preferences_service.dart
  - Add shuffle, repeat, resume, recent searches getters/setters

lib/features/player/presentation/audio_player_provider.dart
  - Track listening (record on track change/stop/background)
  - Persist shuffle/repeat on change
  - Load shuffle/repeat on init
  - Save playback state for resume

lib/features/settings/presentation/settings_page.dart
  - Import and add StatsSection widget

lib/features/search/presentation/search_page.dart
  - Show RecentSearches when search field empty
  - Save search query on submit

lib/features/library/presentation/library_page.dart
  - Add JumpBackIn row at top
```

---

## Implementation Order

1. **Data layer first**
   - ListeningRecord Hive model + adapter
   - ListeningStatsRepository
   - PreferencesService additions

2. **Tracking integration**
   - AudioPlayerProvider listening tracking
   - Persist/restore shuffle, repeat
   - Playback state resume

3. **Stats computation**
   - ListeningStats models
   - ListeningStatsService

4. **UI components**
   - StatsSection for settings
   - RecentSearches for search
   - JumpBackIn for library

5. **Polish**
   - Loading states, error handling
   - Clear data confirmations
   - Empty states

---

## Testing Notes

- Test listening tracking with various scenarios (skip, complete, background)
- Verify stats computation accuracy with known data
- Test resume playback after force-quit
- Test recent searches persistence and limit (20 max)
- Performance test stats computation with large datasets
