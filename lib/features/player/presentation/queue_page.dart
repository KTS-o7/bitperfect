import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:bitperfect/features/player/domain/queue_item.dart';
import 'package:bitperfect/features/search/domain/track.dart';
import 'package:bitperfect/shared/widgets/cover_art_image.dart';

import 'audio_player_provider.dart';

/// Queue management page showing the currently playing track and upcoming queue
/// items with drag-to-reorder and swipe-to-dismiss.
class QueuePage extends ConsumerWidget {
  const QueuePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentTrack = ref.watch(
      playerStateProvider.select((s) => s.currentTrack),
    );
    final queue = ref.watch(queueProvider);
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Queue'),
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          onPressed: () => context.pop(),
        ),
        actions: [
          if (queue.isNotEmpty)
            TextButton(
              onPressed: () => _showClearConfirmation(context, ref),
              child: Text(
                'Clear',
                style: textTheme.labelLarge?.copyWith(
                  color: colorScheme.primary,
                ),
              ),
            ),
        ],
      ),
      body: queue.isEmpty && currentTrack == null
          ? _EmptyState(colorScheme: colorScheme, textTheme: textTheme)
          : _QueueContent(currentTrack: currentTrack, queue: queue),
    );
  }

  void _showClearConfirmation(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;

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
            child: Text('Clear', style: TextStyle(color: colorScheme.error)),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Empty state
// ---------------------------------------------------------------------------

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.colorScheme, required this.textTheme});

  final ColorScheme colorScheme;
  final TextTheme textTheme;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.queue_music_rounded,
            size: 64,
            color: colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
          ),
          const SizedBox(height: 16),
          Text(
            'Queue is empty',
            style: textTheme.titleMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Add tracks from search or an album',
            style: textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Queue content: currently playing + reorderable list
// ---------------------------------------------------------------------------

class _QueueContent extends ConsumerWidget {
  const _QueueContent({required this.currentTrack, required this.queue});

  final Track? currentTrack;
  final List<QueueItem> queue;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return CustomScrollView(
      slivers: [
        // -- Currently playing section --------------------------------------
        if (currentTrack != null)
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: Text(
                    'Now Playing',
                    style: textTheme.labelLarge?.copyWith(
                      color: colorScheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                _NowPlayingCard(track: currentTrack!),
                if (queue.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                    child: Text(
                      'Up Next',
                      style: textTheme.labelLarge?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
          ),

        // -- Reorderable queue list ------------------------------------------
        if (queue.isNotEmpty)
          SliverPadding(
            padding: const EdgeInsets.only(bottom: 80),
            sliver: SliverReorderableList(
              itemCount: queue.length,
              onReorder: (oldIndex, newIndex) {
                // ReorderableListView provides newIndex that accounts for the
                // shifting of items, but SliverReorderableList does the same.
                if (oldIndex < newIndex) {
                  newIndex -= 1;
                }
                ref.read(queueProvider.notifier).reorder(oldIndex, newIndex);
              },
              itemBuilder: (context, index) {
                final item = queue[index];
                return _QueueItemTile(
                  key: ValueKey(item.queueId),
                  index: index,
                  queueItem: item,
                );
              },
            ),
          ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Currently-playing card (highlighted)
// ---------------------------------------------------------------------------

class _NowPlayingCard extends StatelessWidget {
  const _NowPlayingCard({required this.track});

  final Track track;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colorScheme.primaryContainer.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: colorScheme.primary.withValues(alpha: 0.3),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          CoverArtImage(
            coverArtId: track.coverArtId,
            size: 48,
            borderRadius: 8,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  track.title,
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: colorScheme.primary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  track.primaryArtist,
                  style: textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(Icons.equalizer_rounded, color: colorScheme.primary, size: 20),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Queue item tile (dismissible + reorderable)
// ---------------------------------------------------------------------------

class _QueueItemTile extends ConsumerWidget {
  const _QueueItemTile({
    super.key,
    required this.index,
    required this.queueItem,
  });

  final int index;
  final QueueItem queueItem;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final track = queueItem.track;

    return Dismissible(
      key: ValueKey('dismiss-${queueItem.queueId}'),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        color: colorScheme.error.withValues(alpha: 0.15),
        child: Icon(Icons.delete_outline_rounded, color: colorScheme.error),
      ),
      onDismissed: (_) {
        ref.read(queueProvider.notifier).removeFromQueue(queueItem.queueId);
      },
      child: ReorderableDragStartListener(
        index: index,
        child: InkWell(
          onTap: () {
            // Jump to this track in the queue and start playback.
            ref
                .read(playerStateProvider.notifier)
                .playFromQueue(queueItem.queueId);
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                // Artwork
                CoverArtImage(
                  coverArtId: track.coverArtId,
                  size: 44,
                  borderRadius: 6,
                ),
                const SizedBox(width: 12),

                // Title + artist
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        track.title,
                        style: textTheme.titleSmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        track.primaryArtist,
                        style: textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),

                // Drag handle
                Icon(
                  Icons.drag_handle_rounded,
                  color: colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
                  size: 24,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
