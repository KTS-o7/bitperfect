# Remaining Bug Fixes Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Fix 34 remaining bugs including silent exception swallowing, fire-and-forget async calls, type safety issues, and hardcoded values.

**Architecture:** Add debug logging to all silent `catch (_)` blocks, fix type safety by replacing `dynamic` with proper types, await fire-and-forget async calls with error handling, and consolidate hardcoded values into constants.

**Tech Stack:** Flutter/Dart, Riverpod, Dio

---

## Phase 1: Critical - Silent Exception Swallowing (6 bugs)

### Task 1: Add logging to recommendations fetch error handler

**Files:**
- Modify: `lib/features/player/presentation/audio_player_provider.dart:911`

**Step 1: Add debug logging to the catch block**

Change line 911 from:
```dart
    } catch (_) {
```
to:
```dart
    } catch (e) {
      debugPrint('[BitPerfect] Failed to fetch recommendations: $e');
```

**Step 2: Verify the change compiles**

Run: `cd /Users/krishnatejaswis/Documents/Personal/bitperfect && flutter analyze lib/features/player/presentation/audio_player_provider.dart`
Expected: No issues

---

### Task 2: Add logging to queue pre-resolution error handler

**Files:**
- Modify: `lib/features/player/presentation/audio_player_provider.dart:1284-1287`

**Step 1: Add debug logging to the catch block**

Change from:
```dart
    } catch (_) {
      // Silently ignore pre-resolution errors. The URL will be resolved
      // on-demand when the track starts playing.
    }
```
to:
```dart
    } catch (e) {
      // Pre-resolution is best-effort. Log for debugging but don't block.
      debugPrint('[BitPerfect] Pre-resolution failed for queue item: $e');
    }
```

**Step 2: Verify the change compiles**

Run: `flutter analyze lib/features/player/presentation/audio_player_provider.dart`
Expected: No issues

---

### Task 3: Fix fire-and-forget async call in history recording

**Files:**
- Modify: `lib/features/library/presentation/history_providers.dart:41-42`

**Step 1: Add error handling to the fire-and-forget call**

Change from:
```dart
    // Save to repository (async, fire-and-forget for responsiveness)
    _repository.record(track);
```
to:
```dart
    // Save to repository (async, fire-and-forget for responsiveness)
    // Use unawaited with error handling to avoid silent failures
    _repository.record(track).catchError((e) {
      debugPrint('[BitPerfect] Failed to save history: $e');
    });
```

**Step 2: Verify the change compiles**

Run: `flutter analyze lib/features/library/presentation/history_providers.dart`
Expected: No issues

---

### Task 4: Add logging to lyrics fallback fetch error

**Files:**
- Modify: `lib/features/lyrics/data/lyrics_datasource.dart:74-76`

**Step 1: Add debug logging to the catch block**

Change from:
```dart
      } catch (_) {
        return null;
      }
```
to:
```dart
      } catch (e) {
        debugPrint('[BitPerfect] Lyrics fallback fetch failed: $e');
        return null;
      }
```

**Step 2: Also fix the outer catch block at line 77-79**

Change from:
```dart
    } catch (_) {
      return null;
    }
```
to:
```dart
    } catch (e) {
      debugPrint('[BitPerfect] Lyrics fetch failed: $e');
      return null;
    }
```

**Step 3: Verify the change compiles**

Run: `flutter analyze lib/features/lyrics/data/lyrics_datasource.dart`
Expected: No issues

---

### Task 5: Add logging to artist mix parsing errors

**Files:**
- Modify: `lib/features/artist/data/artist_repository_impl.dart:43`

**Step 1: Add import for foundation (debugPrint)**

Add at top of file after existing imports:
```dart
import 'package:flutter/foundation.dart';
```

**Step 2: Add debug logging to the catch block**

Change from:
```dart
        } catch (_) {
          // Skip unparseable items.
        }
```
to:
```dart
        } catch (e) {
          // Skip unparseable items but log for debugging.
          debugPrint('[BitPerfect] Failed to parse artist mix track: $e');
        }
```

**Step 3: Verify the change compiles**

Run: `flutter analyze lib/features/artist/data/artist_repository_impl.dart`
Expected: No issues

---

### Task 6: Add logging to recommendations parsing errors

**Files:**
- Modify: `lib/features/player/data/recommendations_datasource.dart:37-39`

**Step 1: Add import for foundation (debugPrint)**

Add at top of file after existing imports:
```dart
import 'package:flutter/foundation.dart';
```

**Step 2: Add debug logging to the catch block**

Change from:
```dart
        } catch (_) {
          // Skip unparseable items.
        }
```
to:
```dart
        } catch (e) {
          // Skip unparseable items but log for debugging.
          debugPrint('[BitPerfect] Failed to parse recommendation track: $e');
        }
```

**Step 3: Verify the change compiles**

Run: `flutter analyze lib/features/player/data/recommendations_datasource.dart`
Expected: No issues

---

### Task 7: Commit Phase 1

**Step 1: Stage and commit**

Run:
```bash
git add -A && git commit -m "fix: add debug logging to silent catch blocks for better debugging"
```

---

## Phase 2: Medium - More Silent Exception Fixes (7 bugs)

### Task 8: Add logging to resume state provider error

**Files:**
- Modify: `lib/features/player/presentation/resume_playback_prompt.dart:43`

**Step 1: Add debug logging to the catch block**

Change from:
```dart
  } catch (_) {
    return null;
  }
```
to:
```dart
  } catch (e) {
    debugPrint('[BitPerfect] Failed to parse resume state: $e');
    return null;
  }
```

**Step 2: Verify the change compiles**

Run: `flutter analyze lib/features/player/presentation/resume_playback_prompt.dart`
Expected: No issues

---

### Task 9: Add logging to history repository corrupt entries

**Files:**
- Modify: `lib/features/library/data/history_repository.dart:82-84`

**Step 1: Add import for foundation (debugPrint)**

Add at top of file after existing imports:
```dart
import 'package:flutter/foundation.dart';
```

**Step 2: Add debug logging to the catch block**

Change from:
```dart
      } catch (_) {
        // Skip corrupt entries.
      }
```
to:
```dart
      } catch (e) {
        // Skip corrupt entries but log for debugging.
        debugPrint('[BitPerfect] Corrupt history entry at $key: $e');
      }
```

**Step 3: Verify the change compiles**

Run: `flutter analyze lib/features/library/data/history_repository.dart`
Expected: No issues

---

### Task 10: Add logging to favorites repository corrupt entries

**Files:**
- Modify: `lib/features/library/data/favorites_repository_impl.dart:34-36`

**Step 1: Add import for foundation (debugPrint)**

Add at top of file after existing imports:
```dart
import 'package:flutter/foundation.dart';
```

**Step 2: Add debug logging to the catch block**

Change from:
```dart
      } catch (_) {
        // Skip corrupt entries.
      }
```
to:
```dart
      } catch (e) {
        // Skip corrupt entries but log for debugging.
        debugPrint('[BitPerfect] Corrupt favorites entry at $key: $e');
      }
```

**Step 3: Verify the change compiles**

Run: `flutter analyze lib/features/library/data/favorites_repository_impl.dart`
Expected: No issues

---

### Task 11: Add logging to album repository cache corruption

**Files:**
- Modify: `lib/features/album/data/album_repository_impl.dart:40-43`

**Step 1: Add import for foundation (debugPrint)**

Add at top of file after existing imports:
```dart
import 'package:flutter/foundation.dart';
```

**Step 2: Add debug logging to the catch block**

Change from:
```dart
      } catch (_) {
        // Corrupt cache entry — fall through to network.
        await _cache.remove(cacheKey);
      }
```
to:
```dart
      } catch (e) {
        // Corrupt cache entry — fall through to network.
        debugPrint('[BitPerfect] Corrupt album cache entry $cacheKey: $e');
        await _cache.remove(cacheKey);
      }
```

**Step 3: Verify the change compiles**

Run: `flutter analyze lib/features/album/data/album_repository_impl.dart`
Expected: No issues

---

### Task 12: Add logging to stream URL extraction error

**Files:**
- Modify: `lib/features/player/data/stream_datasource.dart:65-67`

**Step 1: Add import for foundation (debugPrint)**

Add at top of file after existing imports:
```dart
import 'package:flutter/foundation.dart';
```

**Step 2: Add debug logging to the catch block**

Change from:
```dart
    } catch (_) {
      return '';
    }
```
to:
```dart
    } catch (e) {
      debugPrint('[BitPerfect] Failed to extract server URL from $fullUrl: $e');
      return '';
    }
```

**Step 3: Verify the change compiles**

Run: `flutter analyze lib/features/player/data/stream_datasource.dart`
Expected: No issues

---

### Task 13: Add logging to lyrics page seek error

**Files:**
- Modify: `lib/features/lyrics/presentation/lyrics_page.dart:421-426`

**Step 1: Add debug logging to the catch block**

Change from:
```dart
    } catch (_) {
      // Silently ignore if the provider is not available.
    }
```
to:
```dart
    } catch (e) {
      // Provider lookup failed - this can happen during widget disposal.
      debugPrint('[BitPerfect] Lyrics seek failed: $e');
    }
```

**Step 2: Verify the change compiles**

Run: `flutter analyze lib/features/lyrics/presentation/lyrics_page.dart`
Expected: No issues

---

### Task 14: Add logging to now_playing_page palette generation error

**Files:**
- Modify: `lib/features/player/presentation/now_playing_page.dart:43-46`

**Step 1: Add import for foundation (debugPrint)**

Check if import exists, add if not:
```dart
import 'package:flutter/foundation.dart';
```

**Step 2: Add debug logging to the catch block**

Change from:
```dart
  } catch (_) {
    return null;
  }
```
to:
```dart
  } catch (e) {
    debugPrint('[BitPerfect] Failed to generate color palette: $e');
    return null;
  }
```

**Step 3: Verify the change compiles**

Run: `flutter analyze lib/features/player/presentation/now_playing_page.dart`
Expected: No issues

---

### Task 15: Commit Phase 2

**Step 1: Stage and commit**

Run:
```bash
git add -A && git commit -m "fix: add debug logging to remaining silent catch blocks"
```

---

## Phase 3: Type Safety Fixes (2 bugs)

### Task 16: Fix dynamic type in history_providers.dart

**Files:**
- Modify: `lib/features/library/presentation/history_providers.dart:40`

**Step 1: Change parameter type from dynamic to Track**

Change from:
```dart
  Future<void> record(dynamic track) async {
```
to:
```dart
  Future<void> record(Track track) async {
```

**Step 2: Remove the unnecessary cast on line 45**

Change from:
```dart
    // Update state incrementally
    final typedTrack = track as Track;
    final entry = HistoryEntry(track: typedTrack);
```
to:
```dart
    // Update state incrementally
    final entry = HistoryEntry(track: track);
```

**Step 3: Update line 49 to use track directly**

Change from:
```dart
    final updated = state.where((e) => e.track.id != typedTrack.id).toList();
```
to:
```dart
    final updated = state.where((e) => e.track.id != track.id).toList();
```

**Step 4: Verify the change compiles**

Run: `flutter analyze lib/features/library/presentation/history_providers.dart`
Expected: No issues

---

### Task 17: Fix dynamic type in search_page.dart

**Files:**
- Modify: `lib/features/search/presentation/search_page.dart:390`

**Step 1: Import Track if not already imported**

The import should already exist at top of file.

**Step 2: Change parameter type from dynamic to Track**

Change from:
```dart
  void _showTrackContextMenu(
    BuildContext context,
    WidgetRef ref,
    dynamic track,
  ) {
```
to:
```dart
  void _showTrackContextMenu(
    BuildContext context,
    WidgetRef ref,
    Track track,
  ) {
```

**Step 3: Verify the change compiles**

Run: `flutter analyze lib/features/search/presentation/search_page.dart`
Expected: No issues

---

### Task 18: Commit Phase 3

**Step 1: Stage and commit**

Run:
```bash
git add -A && git commit -m "fix: replace dynamic types with proper Track type for type safety"
```

---

## Phase 4: Constants Consolidation (Create constants file)

### Task 19: Create app_defaults.dart constants file

**Files:**
- Create: `lib/core/constants/app_defaults.dart`

**Step 1: Create the constants file**

```dart
/// Default configuration values used throughout the app.
///
/// Centralizes magic numbers and configurable defaults for easier
/// maintenance and potential future user configuration.
abstract final class AppDefaults {
  // ---------------------------------------------------------------------------
  // History & Storage
  // ---------------------------------------------------------------------------

  /// Maximum number of play history entries to keep.
  static const int maxHistoryEntries = 200;

  /// Maximum number of recent searches to store.
  static const int maxRecentSearches = 20;

  // ---------------------------------------------------------------------------
  // Caching
  // ---------------------------------------------------------------------------

  /// Search results cache size (number of queries).
  static const int searchCacheMaxSize = 100;

  /// Search results cache TTL.
  static const Duration searchCacheDuration = Duration(minutes: 5);

  /// Lyrics cache TTL.
  static const Duration lyricsCacheTtl = Duration(hours: 24);

  // ---------------------------------------------------------------------------
  // Stats & Analytics
  // ---------------------------------------------------------------------------

  /// Number of days to retain detailed listening stats.
  static const int statsRetentionDays = 90;

  /// Maximum detailed listening records to store.
  static const int maxDetailedStatsRecords = 10000;

  // ---------------------------------------------------------------------------
  // Playback
  // ---------------------------------------------------------------------------

  /// Stream URL expiry time in minutes.
  static const int streamUrlExpiryMinutes = 5;

  /// Number of upcoming tracks to pre-resolve URLs for.
  static const int preResolveWindowSize = 2;

  // ---------------------------------------------------------------------------
  // UI Colors
  // ---------------------------------------------------------------------------

  /// Gold color used to indicate lossless audio quality.
  static const int losslessGoldColorValue = 0xFFFFD54F;
}
```

**Step 2: Verify the file compiles**

Run: `flutter analyze lib/core/constants/app_defaults.dart`
Expected: No issues

---

### Task 20: Update history_repository.dart to use constant

**Files:**
- Modify: `lib/features/library/data/history_repository.dart:31`

**Step 1: Add import**

Add after existing imports:
```dart
import 'package:bitperfect/core/constants/app_defaults.dart';
```

**Step 2: Update the constant reference**

Change from:
```dart
  static const int _maxEntries = 200;
```
to:
```dart
  static const int _maxEntries = AppDefaults.maxHistoryEntries;
```

**Step 3: Verify the change compiles**

Run: `flutter analyze lib/features/library/data/history_repository.dart`
Expected: No issues

---

### Task 21: Update history_providers.dart to use constant

**Files:**
- Modify: `lib/features/library/presentation/history_providers.dart:15`

**Step 1: Add import**

Add after existing imports:
```dart
import 'package:bitperfect/core/constants/app_defaults.dart';
```

**Step 2: Update the constant reference**

Change from:
```dart
/// Maximum history entries (must match HistoryRepository._maxEntries).
const _maxHistoryEntries = 200;
```
to:
```dart
/// Maximum history entries (uses centralized constant).
const _maxHistoryEntries = AppDefaults.maxHistoryEntries;
```

**Step 3: Verify the change compiles**

Run: `flutter analyze lib/features/library/presentation/history_providers.dart`
Expected: No issues

---

### Task 22: Update stream_manifest.dart to use constant

**Files:**
- Modify: `lib/features/player/domain/stream_manifest.dart:51`

**Step 1: Add import**

Add after existing imports:
```dart
import 'package:bitperfect/core/constants/app_defaults.dart';
```

**Step 2: Update the expiry check**

Change from:
```dart
        DateTime.now().difference(resolvedAt).inMinutes >= 5;
```
to:
```dart
        DateTime.now().difference(resolvedAt).inMinutes >= AppDefaults.streamUrlExpiryMinutes;
```

**Step 3: Verify the change compiles**

Run: `flutter analyze lib/features/player/domain/stream_manifest.dart`
Expected: No issues

---

### Task 23: Commit Phase 4

**Step 1: Stage and commit**

Run:
```bash
git add -A && git commit -m "refactor: consolidate magic numbers into AppDefaults constants"
```

---

## Phase 5: Final Verification

### Task 24: Run full analysis

**Step 1: Run flutter analyze on entire project**

Run: `flutter analyze`
Expected: No issues found

---

### Task 25: Run tests

**Step 1: Run all tests**

Run: `flutter test`
Expected: All tests pass

---

## Summary

| Phase | Tasks | Description |
|-------|-------|-------------|
| 1 | 1-7 | Critical silent exception fixes with logging |
| 2 | 8-15 | Medium silent exception fixes with logging |
| 3 | 16-18 | Type safety fixes (dynamic -> Track) |
| 4 | 19-23 | Constants consolidation |
| 5 | 24-25 | Verification |

**Total: 25 tasks, 4 commits**
