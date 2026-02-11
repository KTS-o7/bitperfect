import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shimmer/shimmer.dart';

import 'package:bitperfect/features/album/domain/album_detail.dart';
import 'package:bitperfect/features/player/presentation/audio_player_provider.dart';
import 'package:bitperfect/features/playlists/presentation/widgets/add_to_playlist_sheet.dart';
import 'package:bitperfect/features/search/domain/track.dart';
import 'package:bitperfect/features/downloads/domain/download_status.dart';
import 'package:bitperfect/features/downloads/presentation/downloads_providers.dart';
import 'package:bitperfect/shared/widgets/cover_art_image.dart';
import 'package:bitperfect/shared/widgets/error_display.dart';

import 'album_providers.dart';

/// Album detail page showing the album header (artwork, metadata, action
/// buttons) and a track list.
///
/// Receives [albumId] as a route parameter string (parsed to int internally).
class AlbumDetailPage extends ConsumerWidget {
  const AlbumDetailPage({super.key, required this.albumId});

  /// The album identifier, received as a String from the GoRouter path param.
  final String albumId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = int.tryParse(albumId);
    if (id == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const ErrorDisplay(message: 'Invalid album ID.'),
      );
    }

    final albumAsync = ref.watch(albumDetailProvider(id));

    return albumAsync.when(
      data: (detail) => _AlbumDetailContent(detail: detail),
      loading: () => _LoadingState(albumId: albumId),
      error: (error, stack) {
        debugPrint('[BitPerfect] Album load error: $error\n$stack');
        return Scaffold(
          appBar: AppBar(),
          body: ErrorDisplay(
            message: 'Failed to load album.\n\n$error',
            onRetry: () => ref.invalidate(albumDetailProvider(id)),
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Album detail content (loaded state)
// ---------------------------------------------------------------------------

class _AlbumDetailContent extends ConsumerWidget {
  const _AlbumDetailContent({required this.detail});

  final AlbumDetail detail;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;
    final tracks = detail.tracks;

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          // -- Expandable AppBar with album artwork -------------------------
          SliverAppBar(
            expandedHeight: 340,
            pinned: true,
            stretch: true,
            backgroundColor: colorScheme.surface,
            leading: IconButton(
              icon: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: colorScheme.surface.withValues(alpha: 0.7),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.arrow_back_rounded),
              ),
              onPressed: () => context.pop(),
            ),
            flexibleSpace: FlexibleSpaceBar(
              background: _AlbumHeader(detail: detail),
              collapseMode: CollapseMode.pin,
            ),
          ),

          // -- Action buttons: Play All / Shuffle / Download -----------------
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => _playAll(ref, tracks, shuffle: false),
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: const Text('Play'),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.tonalIcon(
                      onPressed: () => _playAll(ref, tracks, shuffle: true),
                      icon: const Icon(Icons.shuffle_rounded),
                      label: const Text('Shuffle'),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  // Download All button
                  _DownloadAllButton(tracks: tracks),
                ],
              ),
            ),
          ),

          // -- Track list ---------------------------------------------------
          SliverList.builder(
            itemCount: tracks.length,
            itemBuilder: (context, index) {
              final track = tracks[index];
              return _AlbumTrackTile(
                track: track,
                trackNumber: track.trackNumber ?? (index + 1),
                onTap: () => _playFromIndex(ref, tracks, index),
                onLongPress: () => _showTrackContextMenu(context, ref, track),
              );
            },
          ),

          // Bottom padding so the mini player does not obscure the last track.
          const SliverToBoxAdapter(child: SizedBox(height: 100)),
        ],
      ),
    );
  }

  void _playAll(WidgetRef ref, List<Track> tracks, {bool shuffle = false}) {
    if (tracks.isEmpty) return;
    ref.read(queueProvider.notifier).playAll(tracks, shuffle: shuffle);
    // Play the first item in the queue.
    final queue = ref.read(queueProvider);
    if (queue.isNotEmpty) {
      ref.read(playerStateProvider.notifier).playFromQueue(queue.first.queueId);
    }
  }

  void _playFromIndex(WidgetRef ref, List<Track> tracks, int index) {
    if (tracks.isEmpty) return;
    // Build queue from the tapped track onward.
    final remaining = tracks.sublist(index);
    ref.read(queueProvider.notifier).playAll(remaining);
    final queue = ref.read(queueProvider);
    if (queue.isNotEmpty) {
      ref.read(playerStateProvider.notifier).playFromQueue(queue.first.queueId);
    }
  }

  void _showTrackContextMenu(BuildContext context, WidgetRef ref, Track track) {
    final colorScheme = Theme.of(context).colorScheme;

    showModalBottomSheet<void>(
      context: context,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(
                Icons.playlist_play_rounded,
                color: colorScheme.primary,
              ),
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
            ListTile(
              leading: Icon(
                Icons.queue_music_rounded,
                color: colorScheme.primary,
              ),
              title: const Text('Add to queue'),
              onTap: () {
                HapticFeedback.lightImpact();
                final messenger = ScaffoldMessenger.of(context);
                Navigator.pop(context);
                ref.read(queueProvider.notifier).addToQueue(track);
                messenger.showSnackBar(
                  SnackBar(
                    content: Text('Added "${track.title}" to queue'),
                    behavior: SnackBarBehavior.floating,
                    duration: const Duration(seconds: 2),
                  ),
                );
              },
            ),
            ListTile(
              leading: Icon(
                Icons.playlist_add_rounded,
                color: colorScheme.primary,
              ),
              title: const Text('Add to playlist'),
              onTap: () {
                Navigator.pop(context);
                showAddToPlaylistSheet(context, track);
              },
            ),
            ListTile(
              leading: Icon(Icons.download_rounded, color: colorScheme.primary),
              title: const Text('Download'),
              onTap: () {
                HapticFeedback.lightImpact();
                final messenger = ScaffoldMessenger.of(context);
                Navigator.pop(context);
                ref.read(downloadsProvider.notifier).download(track);
                messenger.showSnackBar(
                  SnackBar(
                    content: Text('Downloading "${track.title}"'),
                    behavior: SnackBarBehavior.floating,
                    duration: const Duration(seconds: 2),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Download All button
// ---------------------------------------------------------------------------

class _DownloadAllButton extends ConsumerWidget {
  const _DownloadAllButton({required this.tracks});

  final List<Track> tracks;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;

    // Count how many tracks are already downloaded or downloading
    final downloadedCount = tracks.where((track) {
      final status = ref.watch(trackDownloadStatusProvider(track.id));
      return status == DownloadStatus.completed ||
          status == DownloadStatus.downloading ||
          status == DownloadStatus.pending;
    }).length;

    final allDownloaded = downloadedCount == tracks.length;
    final someDownloading = downloadedCount > 0 && !allDownloaded;

    return FilledButton.tonalIcon(
      onPressed: allDownloaded ? null : () => _downloadAll(context, ref),
      icon: Icon(
        allDownloaded ? Icons.download_done_rounded : Icons.download_rounded,
        size: 20,
      ),
      label: Text(
        allDownloaded
            ? 'Done'
            : someDownloading
            ? '$downloadedCount/${tracks.length}'
            : 'Save',
      ),
      style: FilledButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
        backgroundColor: allDownloaded
            ? colorScheme.surfaceContainerHighest
            : null,
      ),
    );
  }

  Future<void> _downloadAll(BuildContext context, WidgetRef ref) async {
    HapticFeedback.lightImpact();

    // Get tracks that aren't already downloaded or downloading
    final tracksToDownload = <Track>[];
    for (final track in tracks) {
      final status = ref.read(trackDownloadStatusProvider(track.id));
      if (status == null ||
          status == DownloadStatus.cancelled ||
          status == DownloadStatus.failed) {
        tracksToDownload.add(track);
      }
    }

    if (tracksToDownload.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('All tracks already downloaded'),
          behavior: SnackBarBehavior.floating,
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }

    // Start downloading all tracks
    final notifier = ref.read(downloadsProvider.notifier);
    int successCount = 0;
    for (final track in tracksToDownload) {
      final success = await notifier.download(track);
      if (success) successCount++;
    }

    if (!context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Downloading $successCount track${successCount == 1 ? '' : 's'}',
        ),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Album header (cover art + metadata overlay)
// ---------------------------------------------------------------------------

class _AlbumHeader extends StatelessWidget {
  const _AlbumHeader({required this.detail});

  final AlbumDetail detail;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final album = detail.album;

    return Stack(
      fit: StackFit.expand,
      children: [
        // Background artwork (blurred + darkened)
        Hero(
          tag: 'album-cover-${album.id}',
          child: CoverArtImage(
            coverArtId: album.coverArtId,
            size: 640,
            borderRadius: 0,
            fit: BoxFit.cover,
          ),
        ),

        // Gradient overlay for readability
        Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.transparent,
                colorScheme.surface.withValues(alpha: 0.5),
                colorScheme.surface,
              ],
              stops: const [0.0, 0.6, 1.0],
            ),
          ),
        ),

        // Album info at the bottom
        Positioned(
          left: 16,
          right: 16,
          bottom: 16,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Album title
              Text(
                album.title,
                style: textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 4),
              // Artist name
              Text(
                album.artistName ?? 'Unknown Artist',
                style: textTheme.bodyLarge?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 4),
              // Metadata row: year, track count, total duration
              Text(
                _buildMetadataString(),
                style: textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _buildMetadataString() {
    final parts = <String>[];

    final year = detail.releaseYear;
    if (year != null) parts.add(year);

    final count = detail.album.numberOfTracks;
    if (count > 0) {
      parts.add('$count ${count == 1 ? 'track' : 'tracks'}');
    }

    parts.add(detail.formattedTotalDuration);

    return parts.join(' \u00B7 ');
  }
}

// ---------------------------------------------------------------------------
// Track tile within the album track list
// ---------------------------------------------------------------------------

class _AlbumTrackTile extends StatelessWidget {
  const _AlbumTrackTile({
    required this.track,
    required this.trackNumber,
    this.onTap,
    this.onLongPress,
  });

  final Track track;
  final int trackNumber;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            // Track number
            SizedBox(
              width: 32,
              child: Text(
                '$trackNumber',
                style: textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(width: 12),

            // Title + artist
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          track.title,
                          style: textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (track.explicit) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: colorScheme.onSurfaceVariant.withValues(
                              alpha: 0.15,
                            ),
                            borderRadius: BorderRadius.circular(3),
                          ),
                          child: Text(
                            'E',
                            style: textTheme.labelSmall?.copyWith(
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              color: colorScheme.onSurfaceVariant,
                              letterSpacing: 0,
                            ),
                          ),
                        ),
                      ],
                    ],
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

            // Duration
            Text(track.formattedDuration, style: textTheme.labelMedium),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Loading state with shimmer
// ---------------------------------------------------------------------------

class _LoadingState extends StatelessWidget {
  const _LoadingState({required this.albumId});

  final String albumId;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      body: CustomScrollView(
        physics: const NeverScrollableScrollPhysics(),
        slivers: [
          // Shimmer header
          SliverAppBar(
            expandedHeight: 340,
            pinned: true,
            flexibleSpace: FlexibleSpaceBar(
              background: Container(color: colorScheme.surfaceContainerHigh),
            ),
          ),

          // Shimmer action buttons
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Shimmer.fromColors(
                baseColor: colorScheme.surfaceContainerHigh,
                highlightColor: colorScheme.surfaceContainerHighest,
                child: Row(
                  children: [
                    Expanded(
                      child: Container(
                        height: 44,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(22),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Container(
                        height: 44,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(22),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Shimmer track list
          SliverList.builder(
            itemCount: 10,
            itemBuilder: (context, index) {
              return Shimmer.fromColors(
                baseColor: colorScheme.surfaceContainerHigh,
                highlightColor: colorScheme.surfaceContainerHighest,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      // Track number placeholder
                      Container(
                        width: 32,
                        height: 14,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              height: 14,
                              width: double.infinity,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Container(
                              height: 12,
                              width: 120,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        width: 36,
                        height: 12,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
