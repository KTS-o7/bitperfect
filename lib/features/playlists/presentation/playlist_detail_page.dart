import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:bitperfect/features/playlists/data/playlist.dart';
import 'package:bitperfect/features/playlists/presentation/playlist_providers.dart';
import 'package:bitperfect/features/player/presentation/audio_player_provider.dart';
import 'package:bitperfect/features/search/domain/track.dart';
import 'package:bitperfect/shared/widgets/cover_art_image.dart';

/// Detail page for a single playlist.
class PlaylistDetailPage extends ConsumerWidget {
  const PlaylistDetailPage({super.key, required this.playlistId});

  final String playlistId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playlistsAsync = ref.watch(playlistNotifierProvider);

    return playlistsAsync.when(
      loading: () => Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      ),
      error: (e, _) => Scaffold(
        appBar: AppBar(),
        body: Center(child: Text('Error: $e')),
      ),
      data: (playlists) {
        final playlist = playlists.where((p) => p.id == playlistId).firstOrNull;

        if (playlist == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(child: Text('Playlist not found')),
          );
        }

        return _PlaylistDetailContent(playlist: playlist);
      },
    );
  }
}

class _PlaylistDetailContent extends ConsumerWidget {
  const _PlaylistDetailContent({required this.playlist});

  final Playlist playlist;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          // App bar with cover art
          _PlaylistAppBar(playlist: playlist),

          // Header with play buttons
          SliverToBoxAdapter(child: _PlaylistHeader(playlist: playlist)),

          // Track list
          if (playlist.tracks.isEmpty)
            SliverFillRemaining(child: _EmptyPlaylist(colorScheme: colorScheme))
          else
            SliverReorderableList(
              itemCount: playlist.tracks.length,
              proxyDecorator: (child, index, animation) {
                return AnimatedBuilder(
                  animation: animation,
                  builder: (context, child) {
                    final scale = lerpDouble(1.0, 1.02, animation.value)!;
                    final elevation = lerpDouble(0, 8, animation.value)!;
                    return Transform.scale(
                      scale: scale,
                      child: Material(
                        elevation: elevation,
                        shadowColor: Colors.black45,
                        borderRadius: BorderRadius.circular(8),
                        child: child,
                      ),
                    );
                  },
                  child: child,
                );
              },
              itemBuilder: (context, index) {
                final playlistTrack = playlist.tracks[index];
                return ReorderableDragStartListener(
                  key: ValueKey(playlistTrack.track.id),
                  index: index,
                  child: _PlaylistTrackTile(
                    playlistTrack: playlistTrack,
                    index: index,
                    playlist: playlist,
                  ),
                );
              },
              onReorder: (oldIndex, newIndex) {
                ref
                    .read(playlistNotifierProvider.notifier)
                    .reorderTracks(playlist.id, oldIndex, newIndex);
              },
            ),

          // Bottom padding
          const SliverToBoxAdapter(child: SizedBox(height: 100)),
        ],
      ),
    );
  }
}

class _PlaylistAppBar extends StatelessWidget {
  const _PlaylistAppBar({required this.playlist});

  final Playlist playlist;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final coverArtIds = playlist.mosaicCoverArtIds;

    return SliverAppBar(
      expandedHeight: 250,
      pinned: true,
      flexibleSpace: FlexibleSpaceBar(
        title: Text(
          playlist.name,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        background: Stack(
          fit: StackFit.expand,
          children: [
            if (coverArtIds.isNotEmpty)
              _buildCoverArt(coverArtIds)
            else
              Container(
                color: colorScheme.surfaceContainerHighest,
                child: Icon(
                  Icons.queue_music_rounded,
                  size: 80,
                  color: colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
                ),
              ),
            // Gradient overlay
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    colorScheme.surface.withValues(alpha: 0.8),
                    colorScheme.surface,
                  ],
                  stops: const [0.0, 0.7, 1.0],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCoverArt(List<String> ids) {
    if (ids.length == 1) {
      return CoverArtImage(coverArtId: ids[0], size: 300);
    }

    // Mosaic
    final paddedIds = List<String>.from(ids);
    while (paddedIds.length < 4) {
      paddedIds.add(paddedIds[paddedIds.length % paddedIds.length]);
    }

    return Column(
      children: [
        Expanded(
          child: Row(
            children: [
              Expanded(
                child: CoverArtImage(coverArtId: paddedIds[0], size: 150),
              ),
              Expanded(
                child: CoverArtImage(coverArtId: paddedIds[1], size: 150),
              ),
            ],
          ),
        ),
        Expanded(
          child: Row(
            children: [
              Expanded(
                child: CoverArtImage(coverArtId: paddedIds[2], size: 150),
              ),
              Expanded(
                child: CoverArtImage(coverArtId: paddedIds[3], size: 150),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PlaylistHeader extends ConsumerWidget {
  const _PlaylistHeader({required this.playlist});

  final Playlist playlist;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${playlist.trackCount} ${playlist.trackCount == 1 ? 'track' : 'tracks'} · ${playlist.formattedDuration}',
            style: textTheme.bodyMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: playlist.tracks.isEmpty
                      ? null
                      : () => _playAll(ref, shuffle: false),
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: const Text('Play All'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: playlist.tracks.isEmpty
                      ? null
                      : () => _playAll(ref, shuffle: true),
                  icon: const Icon(Icons.shuffle_rounded),
                  label: const Text('Shuffle'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _playAll(WidgetRef ref, {required bool shuffle}) {
    final tracks = playlist.tracks.map((pt) => pt.track).toList();
    if (tracks.isEmpty) return;

    final queueNotifier = ref.read(queueProvider.notifier);
    queueNotifier.playAll(tracks, shuffle: shuffle);

    final playerNotifier = ref.read(playerStateProvider.notifier);
    final queue = ref.read(queueProvider);
    if (queue.isNotEmpty) {
      playerNotifier.playFromQueue(queue.first.queueId);
    }
  }
}

class _PlaylistTrackTile extends ConsumerWidget {
  const _PlaylistTrackTile({
    required this.playlistTrack,
    required this.index,
    required this.playlist,
  });

  final PlaylistTrack playlistTrack;
  final int index;
  final Playlist playlist;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final track = playlistTrack.track;
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Material(
      color: Colors.transparent,
      child: ListTile(
        onTap: () => _playFromHere(ref),
        onLongPress: () => _showOptions(context, ref),
        contentPadding: const EdgeInsets.only(left: 8, right: 16),
        leading: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Drag handle
            ReorderableDragStartListener(
              index: index,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Icon(
                  Icons.drag_handle_rounded,
                  color: colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
                ),
              ),
            ),
            // Cover art
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: track.coverArtId != null
                  ? CoverArtImage(coverArtId: track.coverArtId!, size: 48)
                  : Container(
                      width: 48,
                      height: 48,
                      color: colorScheme.surfaceContainerHighest,
                      child: Icon(
                        Icons.music_note,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
            ),
          ],
        ),
        title: Text(
          track.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500),
        ),
        subtitle: Text(
          track.primaryArtist,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: textTheme.bodySmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        trailing: Text(
          _formatDuration(track.duration),
          style: textTheme.bodySmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }

  void _playFromHere(WidgetRef ref) {
    final tracks = playlist.tracks.map((pt) => pt.track).toList();

    final queueNotifier = ref.read(queueProvider.notifier);
    queueNotifier.playAll(tracks);
    queueNotifier.setCurrentIndex(index);

    final playerNotifier = ref.read(playerStateProvider.notifier);
    final queue = ref.read(queueProvider);
    if (index < queue.length) {
      playerNotifier.playFromQueue(queue[index].queueId);
    }
  }

  void _showOptions(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;

    showModalBottomSheet(
      context: context,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(
                Icons.play_arrow_rounded,
                color: colorScheme.primary,
              ),
              title: const Text('Play'),
              onTap: () {
                Navigator.pop(context);
                ref
                    .read(playerStateProvider.notifier)
                    .play(playlistTrack.track);
              },
            ),
            ListTile(
              leading: Icon(Icons.playlist_play, color: colorScheme.primary),
              title: const Text('Play next'),
              onTap: () {
                Navigator.pop(context);
                ref.read(queueProvider.notifier).playNext(playlistTrack.track);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      'Playing "${playlistTrack.track.title}" next',
                    ),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              },
            ),
            ListTile(
              leading: Icon(Icons.queue_music, color: colorScheme.primary),
              title: const Text('Add to queue'),
              onTap: () {
                Navigator.pop(context);
                ref
                    .read(queueProvider.notifier)
                    .addToQueue(playlistTrack.track);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      'Added "${playlistTrack.track.title}" to queue',
                    ),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              },
            ),
            if (playlistTrack.track.albumId != null)
              ListTile(
                leading: Icon(Icons.album, color: colorScheme.primary),
                title: const Text('Go to album'),
                onTap: () {
                  Navigator.pop(context);
                  context.push('/album/${playlistTrack.track.albumId}');
                },
              ),
            const Divider(),
            ListTile(
              leading: Icon(
                Icons.remove_circle_outline,
                color: colorScheme.error,
              ),
              title: Text(
                'Remove from playlist',
                style: TextStyle(color: colorScheme.error),
              ),
              onTap: () {
                Navigator.pop(context);
                _showRemoveConfirmation(
                  context,
                  ref,
                  playlist,
                  playlistTrack.track,
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  String _formatDuration(int seconds) {
    final minutes = seconds ~/ 60;
    final secs = seconds % 60;
    return '$minutes:${secs.toString().padLeft(2, '0')}';
  }

  void _showRemoveConfirmation(
    BuildContext context,
    WidgetRef ref,
    Playlist playlist,
    Track track,
  ) {
    final colorScheme = Theme.of(context).colorScheme;

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remove from playlist?'),
        content: Text('Remove "${track.title}" from "${playlist.name}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(dialogContext);
              final success = await ref
                  .read(playlistNotifierProvider.notifier)
                  .removeTrack(playlist.id, track.id);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      success
                          ? 'Removed "${track.title}"'
                          : 'Failed to remove track',
                    ),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              }
            },
            child: Text('Remove', style: TextStyle(color: colorScheme.error)),
          ),
        ],
      ),
    );
  }
}

class _EmptyPlaylist extends StatelessWidget {
  const _EmptyPlaylist({required this.colorScheme});

  final ColorScheme colorScheme;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.music_off_rounded,
            size: 64,
            color: colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
          ),
          const SizedBox(height: 16),
          Text(
            'No tracks yet',
            style: textTheme.titleMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Add tracks from search or albums',
            style: textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
