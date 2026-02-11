# UX Polish Phase 2 - Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Fix remaining UX issues identified in the code audit to make the app production-ready with excellent user experience.

**Architecture:** Add confirmation dialogs for destructive actions, implement pull-to-refresh patterns, add haptic feedback throughout, improve accessibility with semantic labels, and fix various feedback/loading state issues.

**Tech Stack:** Flutter/Dart, Riverpod, HapticFeedback, Semantics, RefreshIndicator

---

## Summary of Issues (12 total)

### High Priority (4 issues)
1. Clear queue without confirmation
2. Remove from playlist without confirmation  
3. Missing pull-to-refresh on list pages
4. Missing semantic labels for accessibility

### Medium Priority (6 issues)
5. No loading state for Play Artist Radio
6. Missing haptic feedback on interactive elements
7. Time ago labels not auto-updating in history
8. GestureDetector instead of InkWell (no ripple)
9. Album track context menu missing error handling
10. Empty Top Artists section needs explanation

### Low Priority (2 issues)
11. Draggable items need visual feedback
12. Lyrics seek failure needs error feedback

---

## Task 1: Add Confirmation for Clearing Queue

**Files:**
- Modify: `lib/features/player/presentation/queue_page.dart`

**Step 1: Add confirmation dialog before clearing queue**

Find the clear button in the app bar actions and wrap the onPressed in a confirmation dialog:

```dart
// Change the clear button onPressed from:
onPressed: () {
  ref.read(queueProvider.notifier).clearQueue();
},

// To:
onPressed: () => _showClearConfirmation(context, ref),
```

**Step 2: Add the confirmation method**

```dart
void _showClearConfirmation(BuildContext context, WidgetRef ref) {
  showDialog(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Clear queue?'),
      content: const Text('This will remove all tracks from the queue.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () {
            Navigator.pop(context);
            ref.read(queueProvider.notifier).clearQueue();
          },
          child: Text(
            'Clear',
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ),
      ],
    ),
  );
}
```

**Step 3: Run analyzer**
```bash
flutter analyze lib/features/player/presentation/queue_page.dart
```

---

## Task 2: Add Confirmation for Removing Track from Playlist

**Files:**
- Modify: `lib/features/playlists/presentation/playlist_detail_page.dart`

**Step 1: Find the remove from playlist action in context menu**

Look for the "Remove from playlist" ListTile and wrap its onTap in a confirmation:

```dart
// Change:
onTap: () {
  Navigator.pop(context);
  ref.read(playlistNotifierProvider.notifier)
      .removeTrack(playlist.id, track.id);
},

// To:
onTap: () {
  Navigator.pop(context);
  _showRemoveConfirmation(context, ref, playlist, track);
},
```

**Step 2: Add the confirmation method**

```dart
void _showRemoveConfirmation(
  BuildContext context, 
  WidgetRef ref, 
  Playlist playlist, 
  Track track,
) {
  showDialog(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Remove from playlist?'),
      content: Text('Remove "${track.title}" from "${playlist.name}"?'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () async {
            Navigator.pop(context);
            final success = await ref
                .read(playlistNotifierProvider.notifier)
                .removeTrack(playlist.id, track.id);
            if (!success && context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Failed to remove track'),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            }
          },
          child: Text(
            'Remove',
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ),
      ],
    ),
  );
}
```

---

## Task 3: Add Pull-to-Refresh on Favorites Page

**Files:**
- Modify: `lib/features/library/presentation/favorites_page.dart`

**Step 1: Add refresh method to FavoritesNotifier**

In `lib/features/library/presentation/favorites_providers.dart`, add:

```dart
Future<void> refresh() async {
  await _loadFavorites();
}
```

**Step 2: Wrap CustomScrollView with RefreshIndicator**

```dart
return RefreshIndicator(
  onRefresh: () => ref.read(favoritesProvider.notifier).refresh(),
  child: CustomScrollView(
    // existing content
  ),
);
```

---

## Task 4: Add Pull-to-Refresh on History Page

**Files:**
- Modify: `lib/features/library/presentation/history_page.dart`
- Modify: `lib/features/library/presentation/history_providers.dart`

**Step 1: Add refresh method to HistoryNotifier**

```dart
Future<void> refresh() async {
  await _load();
}
```

**Step 2: Wrap CustomScrollView with RefreshIndicator**

```dart
return RefreshIndicator(
  onRefresh: () => ref.read(historyProvider.notifier).refresh(),
  child: CustomScrollView(
    // existing content
  ),
);
```

---

## Task 5: Add Pull-to-Refresh on Home Page

**Files:**
- Modify: `lib/features/home/presentation/home_page.dart`

**Step 1: Add refresh callback that invalidates providers**

```dart
Future<void> _onRefresh(WidgetRef ref) async {
  ref.invalidate(topArtistsProvider);
  ref.invalidate(historyProvider);
  // Wait for rebuild
  await Future.delayed(const Duration(milliseconds: 100));
}
```

**Step 2: Wrap body with RefreshIndicator**

```dart
RefreshIndicator(
  onRefresh: () => _onRefresh(ref),
  child: CustomScrollView(
    // existing slivers
  ),
)
```

---

## Task 6: Add Haptic Feedback to Key Interactive Elements

**Files to modify:**
- `lib/features/library/presentation/favorites_page.dart`
- `lib/features/album/presentation/album_detail_page.dart`
- `lib/features/playlists/presentation/playlist_detail_page.dart`
- `lib/features/search/presentation/search_page.dart`

**Pattern to apply:**

Add `import 'package:flutter/services.dart';` and then:

```dart
// Before action:
HapticFeedback.lightImpact();
// or for toggles:
HapticFeedback.selectionClick();
```

Apply to:
- Play buttons (lightImpact)
- Favorite toggles (selectionClick)
- Add to queue actions (lightImpact)
- Play next actions (lightImpact)

---

## Task 7: Fix Time Ago Labels Not Updating

**Files:**
- Modify: `lib/features/library/presentation/history_page.dart`

**Step 1: Convert _TimeAgo to StatefulWidget with Timer**

```dart
class _TimeAgo extends StatefulWidget {
  const _TimeAgo({required this.dateTime});
  final DateTime dateTime;

  @override
  State<_TimeAgo> createState() => _TimeAgoState();
}

class _TimeAgoState extends State<_TimeAgo> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    // Refresh every minute
    _timer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // existing build logic using widget.dateTime
  }
}
```

---

## Task 8: Replace GestureDetector with InkWell

**Files:**
- Modify: `lib/features/home/presentation/home_page.dart` (_TopArtistChip)
- Modify: `lib/features/library/presentation/widgets/jump_back_in.dart` (_JumpBackInCard)

**Pattern:**

```dart
// Change:
GestureDetector(
  onTap: () => ...,
  child: Container(...),
)

// To:
Material(
  color: Colors.transparent,
  child: InkWell(
    onTap: () => ...,
    borderRadius: BorderRadius.circular(8),
    child: Container(...),
  ),
)
```

---

## Task 9: Add Error Handling to Album Context Menu

**Files:**
- Modify: `lib/features/album/presentation/album_detail_page.dart`

**Step 1: Add SnackBar feedback to Play Next and Add to Queue**

```dart
ListTile(
  leading: Icon(Icons.playlist_play, color: colorScheme.primary),
  title: const Text('Play next'),
  onTap: () {
    HapticFeedback.lightImpact();
    final messenger = ScaffoldMessenger.of(context);
    Navigator.pop(context);
    ref.read(queueProvider.notifier).playNext(track);
    messenger.showSnackBar(
      SnackBar(
        content: Text('Playing "${track.title}" next'),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  },
),
```

Apply same pattern to "Add to queue".

---

## Task 10: Add Explanation for Empty Top Artists

**Files:**
- Modify: `lib/features/home/presentation/home_page.dart`

**Step 1: Replace SizedBox.shrink() with informative empty state**

```dart
if (stats.topArtists.isEmpty) {
  return SliverToBoxAdapter(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(Icons.music_note_rounded, 
                 color: colorScheme.onSurfaceVariant),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Your top artists will appear here as you listen to music',
                style: TextStyle(color: colorScheme.onSurfaceVariant),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
```

---

## Task 11: Add Visual Feedback for Draggable Playlist Items

**Files:**
- Modify: `lib/features/playlists/presentation/playlist_detail_page.dart`

**Step 1: Use proxyDecorator on ReorderableListView**

```dart
ReorderableListView.builder(
  proxyDecorator: (child, index, animation) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, child) {
        final scale = Curves.easeInOut.transform(animation.value);
        final elevation = lerpDouble(0, 8, scale)!;
        return Material(
          elevation: elevation,
          shadowColor: Colors.black45,
          borderRadius: BorderRadius.circular(8),
          child: child,
        );
      },
      child: child,
    );
  },
  // ... rest of the builder
)
```

---

## Task 12: Add Error Feedback for Lyrics Seek

**Files:**
- Modify: `lib/features/lyrics/presentation/lyrics_page.dart`

**Step 1: Show SnackBar when seek fails**

```dart
void _seekToLine(WidgetRef ref, Duration position) {
  try {
    ref.read(playerStateProvider.notifier).seek(position);
  } catch (e) {
    debugPrint('[BitPerfect] Failed to seek to lyric line: $e');
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Failed to seek to this line'),
          behavior: SnackBarBehavior.floating,
          duration: Duration(seconds: 2),
        ),
      );
    }
  }
}
```

---

## Task 13: Add Basic Semantic Labels (Critical Accessibility)

**Files to modify:**
- `lib/features/search/presentation/widgets/track_tile.dart`
- `lib/features/player/presentation/mini_player.dart`
- `lib/features/player/presentation/now_playing_page.dart`

**Pattern:**

```dart
Semantics(
  label: 'Track: ${track.title} by ${track.primaryArtist}',
  button: true,
  child: InkWell(
    // existing widget
  ),
)
```

For icon buttons:
```dart
IconButton(
  icon: ...,
  onPressed: ...,
  tooltip: 'Play', // Already provides semantics
)
```

For quality badges:
```dart
Semantics(
  label: 'Lossless quality',
  child: Container(
    // badge widget
  ),
)
```

---

## Verification Checklist

After all tasks are complete, verify:

- [ ] `flutter analyze` - No issues
- [ ] `flutter test` - All tests pass
- [ ] Clear queue shows confirmation dialog
- [ ] Remove from playlist shows confirmation dialog
- [ ] Pull-to-refresh works on Favorites, History, Home
- [ ] Haptic feedback on play/favorite/queue actions
- [ ] Time ago labels update in history page
- [ ] Tappable elements have ripple effect
- [ ] Album context menu shows SnackBar feedback
- [ ] Empty Top Artists shows explanation
- [ ] Draggable items have elevation when dragging
- [ ] Lyrics seek failure shows SnackBar

---

## Estimated Time

| Priority | Tasks | Est. Time |
|----------|-------|-----------|
| High | 4 | 45 min |
| Medium | 6 | 60 min |
| Low | 2 | 20 min |
| **Total** | **12** | **~2 hours** |
