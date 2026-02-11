import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:bitperfect/features/downloads/data/download_record.dart';
import 'package:bitperfect/features/downloads/domain/download_status.dart';
import 'package:bitperfect/features/downloads/presentation/downloads_providers.dart';
import 'package:bitperfect/features/player/presentation/audio_player_provider.dart';
import 'package:bitperfect/shared/widgets/cover_art_image.dart';

/// Page displaying all downloads with management capabilities.
///
/// Shows downloads organized by status (Downloading, Failed, Downloaded) with
/// options to play, retry, cancel, or delete downloads.
class DownloadsPage extends ConsumerWidget {
  const DownloadsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(downloadsProvider);
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Downloads'),
        centerTitle: true,
        actions: [
          if (state.downloads.isNotEmpty)
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert),
              tooltip: 'More options',
              onSelected: (value) => _handleMenuAction(context, ref, value),
              itemBuilder: (context) => [
                const PopupMenuItem(
                  value: 'clear_completed',
                  child: Row(
                    children: [
                      Icon(Icons.check_circle_outline, size: 20),
                      SizedBox(width: 12),
                      Text('Clear completed'),
                    ],
                  ),
                ),
                const PopupMenuItem(
                  value: 'delete_all',
                  child: Row(
                    children: [
                      Icon(Icons.delete_sweep_outlined, size: 20),
                      SizedBox(width: 12),
                      Text('Delete all'),
                    ],
                  ),
                ),
              ],
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.read(downloadsProvider.notifier).refresh(),
        child: _buildBody(context, state, colorScheme, textTheme, ref),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    DownloadsState state,
    ColorScheme colorScheme,
    TextTheme textTheme,
    WidgetRef ref,
  ) {
    // Loading state
    if (state.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    // Error state
    if (state.error != null) {
      return ListView(
        children: [
          SizedBox(
            height: MediaQuery.of(context).size.height * 0.6,
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.error_outline_rounded,
                    size: 64,
                    color: colorScheme.error.withValues(alpha: 0.7),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    state.error!,
                    style: textTheme.titleMedium?.copyWith(
                      color: colorScheme.error,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: () =>
                        ref.read(downloadsProvider.notifier).refresh(),
                    icon: const Icon(Icons.refresh),
                    label: const Text('Retry'),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    // Empty state
    if (state.downloads.isEmpty) {
      return ListView(
        children: [
          SizedBox(
            height: MediaQuery.of(context).size.height * 0.6,
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.download_rounded,
                    size: 64,
                    color: colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'No downloads yet',
                    style: textTheme.titleMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Tap the download icon on any track to save it offline',
                    style: textTheme.bodySmall,
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    // Downloads list
    return CustomScrollView(
      slivers: [
        // Storage info card
        SliverToBoxAdapter(
          child: _StorageInfoCard(
            totalTracks: state.completed.length,
            totalSize: state.totalSize,
          ),
        ),

        // Downloading section
        if (state.inProgress.isNotEmpty) ...[
          _SectionHeader(title: 'DOWNLOADING', count: state.inProgress.length),
          SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) => _DownloadTile(
                record: state.inProgress[index],
                onDelete: () =>
                    _confirmDelete(context, ref, state.inProgress[index]),
              ),
              childCount: state.inProgress.length,
            ),
          ),
        ],

        // Failed section
        if (state.failed.isNotEmpty) ...[
          _SectionHeader(title: 'FAILED', count: state.failed.length),
          SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) => _DownloadTile(
                record: state.failed[index],
                onDelete: () =>
                    _confirmDelete(context, ref, state.failed[index]),
              ),
              childCount: state.failed.length,
            ),
          ),
        ],

        // Downloaded section
        if (state.completed.isNotEmpty) ...[
          _SectionHeader(title: 'DOWNLOADED', count: state.completed.length),
          SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) => _DownloadTile(
                record: state.completed[index],
                onDelete: () =>
                    _confirmDelete(context, ref, state.completed[index]),
              ),
              childCount: state.completed.length,
            ),
          ),
        ],

        // Bottom padding for mini player
        const SliverPadding(padding: EdgeInsets.only(bottom: 80)),
      ],
    );
  }

  Future<void> _handleMenuAction(
    BuildContext context,
    WidgetRef ref,
    String action,
  ) async {
    switch (action) {
      case 'clear_completed':
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Clear completed downloads?'),
            content: const Text(
              'This will remove all completed downloads and their files. This action cannot be undone.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Clear'),
              ),
            ],
          ),
        );
        if (confirmed == true) {
          HapticFeedback.mediumImpact();
          final state = ref.read(downloadsProvider);
          for (final record in state.completed) {
            await ref.read(downloadsProvider.notifier).delete(record.trackId);
          }
        }
      case 'delete_all':
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Delete all downloads?'),
            content: const Text(
              'This will remove all downloads and their files, including those in progress. This action cannot be undone.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.error,
                ),
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Delete All'),
              ),
            ],
          ),
        );
        if (confirmed == true) {
          HapticFeedback.mediumImpact();
          await ref.read(downloadsProvider.notifier).deleteAll();
        }
    }
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    DownloadRecord record,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete download?'),
        content: Text(
          'Remove "${record.track.title}" from downloads? The file will be deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      HapticFeedback.mediumImpact();
      await ref.read(downloadsProvider.notifier).delete(record.trackId);
    }
  }
}

// ---------------------------------------------------------------------------
// Storage info card
// ---------------------------------------------------------------------------

class _StorageInfoCard extends StatelessWidget {
  const _StorageInfoCard({required this.totalTracks, required this.totalSize});

  final int totalTracks;
  final int totalSize;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Card(
      margin: const EdgeInsets.all(16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(Icons.folder_rounded, size: 40, color: colorScheme.primary),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$totalTracks track${totalTracks == 1 ? '' : 's'} downloaded',
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _formatSize(totalSize),
                    style: textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Section header
// ---------------------------------------------------------------------------

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.count});

  final String title;
  final int count;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Text(
          '$title ($count)',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            letterSpacing: 1.2,
            color: colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Download tile
// ---------------------------------------------------------------------------

class _DownloadTile extends ConsumerWidget {
  const _DownloadTile({required this.record, required this.onDelete});

  final DownloadRecord record;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final track = record.track;

    return Dismissible(
      key: ValueKey('download-${record.trackId}'),
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) async {
        onDelete();
        return false; // We handle deletion in onDelete
      },
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        color: colorScheme.error,
        child: Icon(Icons.delete_rounded, color: colorScheme.onError),
      ),
      child: Semantics(
        label:
            'Download: ${track.title} by ${track.primaryArtist}, ${_getStatusLabel()}',
        button: record.status == DownloadStatus.completed,
        child: InkWell(
          onTap: record.status == DownloadStatus.completed
              ? () => _playTrack(context, ref)
              : null,
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                // Album art with overlay
                Stack(
                  children: [
                    CoverArtImage(
                      coverArtId: track.coverArtId,
                      size: 48,
                      borderRadius: 6,
                    ),
                    _buildOverlay(colorScheme),
                  ],
                ),
                const SizedBox(width: 12),

                // Title and subtitle
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        track.title,
                        style: textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _buildSubtitle(),
                        style: textTheme.bodySmall?.copyWith(
                          color: _getSubtitleColor(colorScheme),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),

                // Action button
                _buildActionButton(context, ref, colorScheme),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildOverlay(ColorScheme colorScheme) {
    return Positioned.fill(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: switch (record.status) {
          DownloadStatus.pending || DownloadStatus.downloading => Container(
            color: Colors.black54,
            child: Center(
              child: SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  value: record.status == DownloadStatus.downloading
                      ? record.progress
                      : null,
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              ),
            ),
          ),
          DownloadStatus.completed => Container(
            color: Colors.black38,
            child: const Center(
              child: Icon(
                Icons.check_circle_rounded,
                color: Colors.white,
                size: 24,
              ),
            ),
          ),
          DownloadStatus.failed => Container(
            color: Colors.black54,
            child: Center(
              child: Icon(
                Icons.error_rounded,
                color: colorScheme.error,
                size: 24,
              ),
            ),
          ),
          DownloadStatus.paused => Container(
            color: Colors.black54,
            child: const Center(
              child: Icon(
                Icons.pause_circle_filled_rounded,
                color: Colors.white,
                size: 24,
              ),
            ),
          ),
          DownloadStatus.cancelled => const SizedBox.shrink(),
        },
      ),
    );
  }

  String _buildSubtitle() {
    switch (record.status) {
      case DownloadStatus.pending:
        return 'Waiting...';
      case DownloadStatus.downloading:
        final percent = (record.progress * 100).toStringAsFixed(0);
        final downloaded = _formatSize(record.downloadedBytes);
        final total = record.fileSize > 0
            ? ' / ${_formatSize(record.fileSize)}'
            : '';
        return '$percent% \u00B7 $downloaded$total';
      case DownloadStatus.paused:
        return 'Paused \u00B7 ${_formatSize(record.downloadedBytes)}';
      case DownloadStatus.completed:
        return '${record.track.primaryArtist} \u00B7 ${record.formattedFileSize}';
      case DownloadStatus.failed:
        return record.errorMessage ?? 'Download failed';
      case DownloadStatus.cancelled:
        return 'Cancelled';
    }
  }

  Color _getSubtitleColor(ColorScheme colorScheme) {
    if (record.status == DownloadStatus.failed) {
      return colorScheme.error;
    }
    return colorScheme.onSurfaceVariant;
  }

  String _getStatusLabel() {
    switch (record.status) {
      case DownloadStatus.pending:
        return 'pending';
      case DownloadStatus.downloading:
        return '${(record.progress * 100).toStringAsFixed(0)}% downloaded';
      case DownloadStatus.paused:
        return 'paused';
      case DownloadStatus.completed:
        return 'completed';
      case DownloadStatus.failed:
        return 'failed';
      case DownloadStatus.cancelled:
        return 'cancelled';
    }
  }

  Widget _buildActionButton(
    BuildContext context,
    WidgetRef ref,
    ColorScheme colorScheme,
  ) {
    switch (record.status) {
      case DownloadStatus.pending:
      case DownloadStatus.downloading:
        // Cancel button
        return IconButton(
          icon: const Icon(Icons.close_rounded),
          tooltip: 'Cancel download',
          onPressed: () {
            HapticFeedback.selectionClick();
            ref.read(downloadsProvider.notifier).cancel(record.trackId);
          },
        );

      case DownloadStatus.paused:
      case DownloadStatus.failed:
        // Retry button
        return IconButton(
          icon: const Icon(Icons.refresh_rounded),
          tooltip: 'Retry download',
          onPressed: () {
            HapticFeedback.selectionClick();
            ref.read(downloadsProvider.notifier).retry(record.trackId);
          },
        );

      case DownloadStatus.completed:
        // Play button
        return IconButton(
          icon: Icon(Icons.play_arrow_rounded, color: colorScheme.primary),
          tooltip: 'Play',
          onPressed: () {
            HapticFeedback.selectionClick();
            _playTrack(context, ref);
          },
        );

      case DownloadStatus.cancelled:
        return const SizedBox.shrink();
    }
  }

  void _playTrack(BuildContext context, WidgetRef ref) {
    ref.read(playerStateProvider.notifier).play(record.track);
    context.push('/now-playing');
  }
}

// ---------------------------------------------------------------------------
// Helper functions
// ---------------------------------------------------------------------------

/// Formats a byte size into a human-readable string (B/KB/MB/GB).
String _formatSize(int bytes) {
  if (bytes == 0) return '0 B';
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) {
    return '${(bytes / 1024).toStringAsFixed(1)} KB';
  }
  if (bytes < 1024 * 1024 * 1024) {
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
  return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
}
