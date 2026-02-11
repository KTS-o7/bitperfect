import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:palette_generator/palette_generator.dart';

import 'package:bitperfect/core/constants/quality_tiers.dart';
import 'package:bitperfect/core/utils/image_url_builder.dart';
import 'package:bitperfect/features/player/domain/playback_state.dart';
import 'package:bitperfect/features/player/domain/stream_manifest.dart';
import 'package:bitperfect/features/search/domain/track.dart';
import 'package:bitperfect/shared/widgets/cover_art_image.dart';

import 'package:bitperfect/features/downloads/domain/download_status.dart';
import 'package:bitperfect/features/downloads/presentation/downloads_providers.dart';
import 'package:bitperfect/features/library/presentation/favorites_providers.dart';
import 'package:bitperfect/features/player/presentation/sleep_timer_provider.dart';
import 'package:bitperfect/features/playlists/presentation/widgets/add_to_playlist_sheet.dart';

import 'audio_player_provider.dart';

// ---------------------------------------------------------------------------
// Dominant color provider — extracts the palette from the current cover art.
// Keyed by trackId so palette is computed only once per track and cached.
// ---------------------------------------------------------------------------

final _dominantColorProvider = FutureProvider.autoDispose.family<Color?, int>((
  ref,
  trackId,
) async {
  final playerState = ref.read(playerStateProvider);
  final track = playerState.currentTrack;
  if (track == null || track.id != trackId) return null;

  final url = buildCoverArtUrl(track.coverArtId, size: 320);
  if (url == null) return null;

  try {
    final palette = await PaletteGenerator.fromImageProvider(
      CachedNetworkImageProvider(url),
      maximumColorCount: 8, // Reduced from 16 for speed
      size: const Size(100, 100), // Sample at lower resolution
    );
    return palette.dominantColor?.color ?? palette.vibrantColor?.color;
  } catch (e) {
    debugPrint('[BitPerfect] Failed to generate color palette: $e');
    return null;
  }
});

// Shuffle & repeat are now public providers in audio_player_provider.dart.

// ---------------------------------------------------------------------------
// NowPlayingPage
// ---------------------------------------------------------------------------

/// Full-screen now-playing page with artwork, seekbar, and transport controls.
class NowPlayingPage extends ConsumerWidget {
  const NowPlayingPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Only rebuild the scaffold when the track or manifest changes.
    final track = ref.watch(playerStateProvider.select((s) => s.currentTrack));
    final manifest = ref.watch(playerStateProvider.select((s) => s.manifest));

    final colorScheme = Theme.of(context).colorScheme;

    // Watch dominant color keyed by trackId — cached across rebuilds.
    final dominantColorAsync = track != null
        ? ref.watch(_dominantColorProvider(track.id))
        : const AsyncValue<Color?>.data(null);

    // Fallback gradient color
    final dominantColor =
        dominantColorAsync.valueOrNull ?? colorScheme.primaryContainer;

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              dominantColor.withValues(alpha: 0.35),
              colorScheme.surface,
              colorScheme.surface,
            ],
            stops: const [0.0, 0.5, 1.0],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // -- Top handle / back button -----------------------------------
              _TopBar(onClose: () => context.pop()),

              const Spacer(flex: 1),

              // -- Artwork ----------------------------------------------------
              _ArtworkSection(track: track),

              const SizedBox(height: 32),

              // -- Track info -------------------------------------------------
              _TrackInfoSection(track: track),

              const SizedBox(height: 24),

              // -- Seekbar (does its own selective watch) ----------------------
              const _SeekbarSection(),

              const SizedBox(height: 16),

              // -- Transport controls (does its own selective watch) -----------
              const _TransportControls(),

              const SizedBox(height: 16),

              // -- Quality badge + lyrics hint --------------------------------
              _BottomInfoRow(manifest: manifest),

              const Spacer(flex: 1),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Top bar with drag handle and close button
// ---------------------------------------------------------------------------

class _TopBar extends ConsumerWidget {
  const _TopBar({required this.onClose});

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;
    final sleepTimer = ref.watch(sleepTimerProvider);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 32),
            onPressed: onClose,
            tooltip: 'Dismiss',
          ),
          const Spacer(),
          // Sleep timer badge
          if (sleepTimer.isActive) _SleepTimerBadge(sleepTimer: sleepTimer),
          if (!sleepTimer.isActive)
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: colorScheme.onSurfaceVariant.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          const Spacer(),
          // Sleep timer button
          IconButton(
            icon: Icon(
              Icons.bedtime_rounded,
              color: sleepTimer.isActive
                  ? colorScheme.primary
                  : colorScheme.onSurfaceVariant,
            ),
            onPressed: () => _showSleepTimerSheet(context, ref),
            tooltip: 'Sleep Timer',
          ),
          IconButton(
            icon: const Icon(Icons.queue_music_rounded),
            onPressed: () => context.push('/queue'),
            tooltip: 'Queue',
          ),
        ],
      ),
    );
  }

  void _showSleepTimerSheet(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;

    showModalBottomSheet<void>(
      context: context,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'Sleep Timer',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
            ),
            for (final option in [
              (SleepTimerMode.off, 'Off', Icons.timer_off_outlined),
              (SleepTimerMode.minutes15, '15 minutes', Icons.timer_outlined),
              (SleepTimerMode.minutes30, '30 minutes', Icons.timer_outlined),
              (SleepTimerMode.minutes45, '45 minutes', Icons.timer_outlined),
              (SleepTimerMode.minutes60, '60 minutes', Icons.timer_outlined),
              (
                SleepTimerMode.endOfTrack,
                'End of track',
                Icons.music_note_rounded,
              ),
            ])
              ListTile(
                leading: Icon(option.$3, color: colorScheme.primary),
                title: Text(option.$2),
                onTap: () {
                  ref.read(sleepTimerProvider.notifier).setMode(option.$1);
                  Navigator.pop(context);
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _SleepTimerBadge extends StatelessWidget {
  const _SleepTimerBadge({required this.sleepTimer});

  final SleepTimerState sleepTimer;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    String label;
    if (sleepTimer.mode == SleepTimerMode.endOfTrack) {
      label = 'End of track';
    } else {
      final mins = sleepTimer.remaining.inMinutes;
      final secs = sleepTimer.remaining.inSeconds % 60;
      label = '$mins:${secs.toString().padLeft(2, '0')}';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: colorScheme.primaryContainer.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.bedtime_rounded, size: 14, color: colorScheme.primary),
          const SizedBox(width: 4),
          Text(
            label,
            style: textTheme.labelSmall?.copyWith(
              color: colorScheme.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Large artwork with Hero animation
// ---------------------------------------------------------------------------

class _ArtworkSection extends StatelessWidget {
  const _ArtworkSection({required this.track});

  final Track? track;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Center(
      child: Hero(
        tag: 'cover-${track?.id ?? 'none'}',
        child: Container(
          width: 300,
          height: 300,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.4),
                blurRadius: 32,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: track?.coverArtId != null
                ? CoverArtImage(
                    coverArtId: track!.coverArtId,
                    size: 300,
                    borderRadius: 16,
                  )
                : Container(
                    color: colorScheme.surfaceContainerHigh,
                    child: Icon(
                      Icons.album_rounded,
                      size: 120,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Track info: title, artist, album
// ---------------------------------------------------------------------------

class _TrackInfoSection extends ConsumerWidget {
  const _TrackInfoSection({required this.track});

  final Track? track;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;

    final isFav = track != null
        ? ref.watch(
            favoritesProvider.select((s) => s.favoriteIds.contains(track!.id)),
          )
        : false;

    // Watch download status for current track
    final downloadStatus = track != null
        ? ref.watch(trackDownloadStatusProvider(track!.id))
        : null;
    final isDownloaded = downloadStatus == DownloadStatus.completed;
    final isDownloading =
        downloadStatus == DownloadStatus.downloading ||
        downloadStatus == DownloadStatus.pending;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Add to playlist button
              SizedBox(
                width: 40,
                height: 40,
                child: track != null
                    ? IconButton(
                        icon: Icon(
                          Icons.playlist_add_rounded,
                          color: colorScheme.onSurfaceVariant,
                          size: 20,
                        ),
                        onPressed: () {
                          HapticFeedback.selectionClick();
                          showAddToPlaylistSheet(context, track!);
                        },
                        tooltip: 'Add to playlist',
                      )
                    : const SizedBox.shrink(),
              ),
              // Download button
              SizedBox(
                width: 40,
                height: 40,
                child: track != null
                    ? IconButton(
                        icon: isDownloading
                            ? SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: colorScheme.primary,
                                ),
                              )
                            : Icon(
                                isDownloaded
                                    ? Icons.download_done_rounded
                                    : Icons.download_outlined,
                                color: isDownloaded
                                    ? colorScheme.primary
                                    : colorScheme.onSurfaceVariant,
                                size: 20,
                              ),
                        onPressed: () async {
                          HapticFeedback.selectionClick();
                          if (isDownloaded) {
                            // Show snackbar that track is already downloaded
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Track already downloaded'),
                                behavior: SnackBarBehavior.floating,
                                duration: Duration(seconds: 2),
                              ),
                            );
                          } else if (!isDownloading) {
                            final success = await ref
                                .read(downloadsProvider.notifier)
                                .download(track!);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    success
                                        ? 'Downloading "${track!.title}"'
                                        : 'Failed to start download',
                                  ),
                                  behavior: SnackBarBehavior.floating,
                                  duration: const Duration(seconds: 2),
                                ),
                              );
                            }
                          }
                        },
                        tooltip: isDownloaded
                            ? 'Downloaded'
                            : isDownloading
                            ? 'Downloading...'
                            : 'Download',
                      )
                    : const SizedBox.shrink(),
              ),
              Flexible(
                child: Text(
                  track?.title ?? 'No Track',
                  style: textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                ),
              ),
              // Favorite button
              SizedBox(
                width: 40,
                height: 40,
                child: track != null
                    ? IconButton(
                        icon: Icon(
                          isFav
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          color: isFav
                              ? Colors.red
                              : colorScheme.onSurfaceVariant,
                          size: 20,
                        ),
                        onPressed: () async {
                          HapticFeedback.selectionClick();
                          final success = await ref
                              .read(favoritesProvider.notifier)
                              .toggle(track!);
                          if (!success && context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Failed to update favorites'),
                                behavior: SnackBarBehavior.floating,
                                duration: Duration(seconds: 2),
                              ),
                            );
                          }
                        },
                        tooltip: isFav
                            ? 'Remove from favorites'
                            : 'Add to favorites',
                      )
                    : const SizedBox.shrink(),
              ),
              // Placeholder for symmetry
              const SizedBox(width: 40, height: 40),
            ],
          ),
          const SizedBox(height: 4),
          // Artist name (tappable to go to artist)
          GestureDetector(
            onTap: track != null && track!.artists.isNotEmpty
                ? () => context.push('/artist/${track!.artists.first.id}')
                : null,
            child: Text(
              track?.primaryArtist ?? 'Unknown Artist',
              style: textTheme.bodyLarge?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
            ),
          ),
          // Album title (tappable to go to album)
          if (track?.albumTitle != null && track!.albumTitle!.isNotEmpty) ...[
            const SizedBox(height: 2),
            GestureDetector(
              onTap: track?.albumId != null
                  ? () => context.push('/album/${track!.albumId}')
                  : null,
              child: Text(
                track!.albumTitle!,
                style: textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Seekbar with buffer overlay and time labels
// ---------------------------------------------------------------------------

class _SeekbarSection extends ConsumerStatefulWidget {
  const _SeekbarSection();

  @override
  ConsumerState<_SeekbarSection> createState() => _SeekbarSectionState();
}

class _SeekbarSectionState extends ConsumerState<_SeekbarSection> {
  /// Whether user is currently dragging the slider.
  bool _isDragging = false;

  /// The position shown while dragging (for instant feedback).
  double _dragValue = 0.0;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    // Selective watches — only rebuilds when these specific values change.
    final position = ref.watch(playerStateProvider.select((s) => s.position));
    final duration = ref.watch(playerStateProvider.select((s) => s.duration));
    final buffered = ref.watch(
      playerStateProvider.select((s) => s.bufferedPosition),
    );

    // Ensure duration is valid (at least 1ms to avoid division by zero)
    final durationMs = duration.inMilliseconds.toDouble().clamp(
      1,
      double.infinity,
    );
    final positionMs = position.inMilliseconds.toDouble().clamp(0, durationMs);
    final bufferedMs = buffered.inMilliseconds.toDouble().clamp(0, durationMs);

    // Use drag value while dragging, otherwise use actual position
    final displayValue = _isDragging ? _dragValue : (positionMs / durationMs);
    final displayPosition = _isDragging
        ? Duration(milliseconds: (_dragValue * durationMs).round())
        : position;

    // Calculate remaining time (ensure it's not negative)
    final remaining = duration > displayPosition
        ? duration - displayPosition
        : Duration.zero;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        children: [
          // Seekbar with buffer underlay
          SizedBox(
            height: 32,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Buffer progress track (background layer)
                Positioned.fill(
                  child: SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: 4,
                      thumbShape: SliderComponentShape.noThumb,
                      overlayShape: SliderComponentShape.noOverlay,
                      activeTrackColor: colorScheme.primary.withValues(
                        alpha: 0.3,
                      ),
                      inactiveTrackColor: colorScheme.onSurfaceVariant
                          .withValues(alpha: 0.15),
                      trackShape: const RoundedRectSliderTrackShape(),
                    ),
                    child: Slider(
                      value: (bufferedMs / durationMs).clamp(0.0, 1.0),
                      onChanged: null,
                    ),
                  ),
                ),
                // Active seekbar (interactive layer)
                Positioned.fill(
                  child: SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: 4,
                      thumbShape: const RoundSliderThumbShape(
                        enabledThumbRadius: 6,
                        pressedElevation: 4,
                      ),
                      overlayShape: const RoundSliderOverlayShape(
                        overlayRadius: 16,
                      ),
                      activeTrackColor: colorScheme.primary,
                      inactiveTrackColor: Colors.transparent,
                      thumbColor: colorScheme.primary,
                      overlayColor: colorScheme.primary.withValues(alpha: 0.2),
                      trackShape: const RoundedRectSliderTrackShape(),
                    ),
                    child: Slider(
                      value: displayValue.clamp(0.0, 1.0),
                      onChangeStart: (value) {
                        setState(() {
                          _isDragging = true;
                          _dragValue = value;
                        });
                      },
                      onChanged: (value) {
                        setState(() {
                          _dragValue = value;
                        });
                      },
                      onChangeEnd: (value) {
                        final newPosition = Duration(
                          milliseconds: (value * durationMs).round(),
                        );
                        ref
                            .read(playerStateProvider.notifier)
                            .seek(newPosition);
                        setState(() {
                          _isDragging = false;
                        });
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Time labels
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _formatDuration(displayPosition),
                  style: textTheme.labelSmall?.copyWith(
                    fontFeatures: [const FontFeature.tabularFigures()],
                  ),
                ),
                Text(
                  '-${_formatDuration(remaining)}',
                  style: textTheme.labelSmall?.copyWith(
                    fontFeatures: [const FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatDuration(Duration d) {
    if (d.isNegative) return '0:00';
    final totalSeconds = d.inSeconds;
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }
}

// ---------------------------------------------------------------------------
// Transport controls: shuffle, prev, play/pause, next, repeat
// ---------------------------------------------------------------------------

class _TransportControls extends ConsumerWidget {
  const _TransportControls();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;

    // Selective watch — only rebuilds when playback status changes,
    // not on every position tick.
    final status = ref.watch(playerStateProvider.select((s) => s.status));
    final isPlaying = status == PlaybackState.playing;
    final isLoading =
        status == PlaybackState.loading || status == PlaybackState.buffering;
    final shuffleEnabled = ref.watch(shuffleEnabledProvider);
    final repeatMode = ref.watch(repeatModeProvider);

    // Watch queue state to determine if skip buttons should be enabled
    final queue = ref.watch(queueProvider);
    final currentIndex = ref.watch(queueProvider.notifier).currentIndex;
    final canSkipPrevious =
        queue.isNotEmpty && (currentIndex > 0 || repeatMode == RepeatMode.all);
    final canSkipNext =
        queue.isNotEmpty &&
        (currentIndex < queue.length - 1 || repeatMode != RepeatMode.off);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          // Shuffle toggle
          IconButton(
            icon: Icon(
              Icons.shuffle_rounded,
              color: shuffleEnabled
                  ? colorScheme.primary
                  : colorScheme.onSurfaceVariant,
            ),
            onPressed: () {
              HapticFeedback.lightImpact();
              final newValue = !shuffleEnabled;
              ref.read(shuffleEnabledProvider.notifier).state = newValue;
              if (newValue) {
                ref.read(queueProvider.notifier).enableShuffle();
              } else {
                ref.read(queueProvider.notifier).disableShuffle();
              }
            },
            tooltip: 'Shuffle',
          ),

          // Skip previous
          IconButton(
            icon: Icon(
              Icons.skip_previous_rounded,
              size: 36,
              color: canSkipPrevious
                  ? null
                  : colorScheme.onSurfaceVariant.withValues(alpha: 0.38),
            ),
            onPressed: canSkipPrevious
                ? () {
                    HapticFeedback.lightImpact();
                    ref.read(playerStateProvider.notifier).skipToPrevious();
                  }
                : null,
            tooltip: 'Previous',
          ),

          // Play / Pause FAB
          SizedBox(
            width: 64,
            height: 64,
            child: FloatingActionButton(
              heroTag: 'now_playing_fab',
              onPressed: () {
                HapticFeedback.lightImpact();
                if (isPlaying) {
                  ref.read(playerStateProvider.notifier).pause();
                } else {
                  ref.read(playerStateProvider.notifier).resume();
                }
              },
              backgroundColor: colorScheme.primary,
              foregroundColor: colorScheme.onPrimary,
              elevation: 4,
              child: isLoading
                  ? SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: colorScheme.onPrimary,
                      ),
                    )
                  : Icon(
                      isPlaying
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
                      size: 36,
                    ),
            ),
          ),

          // Skip next
          IconButton(
            icon: Icon(
              Icons.skip_next_rounded,
              size: 36,
              color: canSkipNext
                  ? null
                  : colorScheme.onSurfaceVariant.withValues(alpha: 0.38),
            ),
            onPressed: canSkipNext
                ? () {
                    HapticFeedback.lightImpact();
                    ref.read(playerStateProvider.notifier).skipToNext();
                  }
                : null,
            tooltip: 'Next',
          ),

          // Repeat toggle: Off → All → One
          IconButton(
            icon: Icon(
              repeatMode == RepeatMode.one
                  ? Icons.repeat_one_rounded
                  : Icons.repeat_rounded,
              color: repeatMode != RepeatMode.off
                  ? colorScheme.primary
                  : colorScheme.onSurfaceVariant,
            ),
            onPressed: () {
              HapticFeedback.lightImpact();
              final next = switch (repeatMode) {
                RepeatMode.off => RepeatMode.all,
                RepeatMode.all => RepeatMode.one,
                RepeatMode.one => RepeatMode.off,
              };
              ref.read(repeatModeProvider.notifier).state = next;
            },
            tooltip: switch (repeatMode) {
              RepeatMode.off => 'Repeat',
              RepeatMode.all => 'Repeat All',
              RepeatMode.one => 'Repeat One',
            },
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Bottom info: quality badge + lyrics hint
// ---------------------------------------------------------------------------

class _BottomInfoRow extends StatelessWidget {
  const _BottomInfoRow({required this.manifest});

  final StreamManifest? manifest;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Quality badge
          _QualityBadge(manifest: manifest),

          // Lyrics button - tap to view
          GestureDetector(
            onTap: () => GoRouter.of(context).push('/lyrics'),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(8)),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Lyrics',
                    style: textTheme.labelSmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 16,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Quality badge chip with fallback indicator
// ---------------------------------------------------------------------------

class _QualityBadge extends ConsumerWidget {
  const _QualityBadge({required this.manifest});

  final StreamManifest? manifest;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    // Get user's preferred quality
    final preferredTier = ref.watch(qualityPreferenceProvider);
    final actualTier = manifest != null
        ? QualityTier.fromApiValue(manifest!.qualityTier)
        : null;

    // Check if we're playing at lower quality than preferred
    final isFallback =
        actualTier != null && _isLowerQuality(actualTier, preferredTier);

    final label = _buildLabel();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: _isLossless
                ? const Color(0xFFFFD54F).withValues(alpha: 0.2)
                : colorScheme.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: _isLossless
                  ? const Color(0xFFFFD54F).withValues(alpha: 0.5)
                  : colorScheme.outlineVariant,
              width: 0.5,
            ),
          ),
          child: Text(
            label,
            style: textTheme.labelSmall?.copyWith(
              color: _isLossless
                  ? const Color(0xFFFFD54F)
                  : colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.5,
            ),
          ),
        ),
        // Show fallback indicator when playing at lower quality
        if (isFallback) ...[
          const SizedBox(height: 4),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.info_outline_rounded,
                size: 12,
                color: colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
              ),
              const SizedBox(width: 4),
              Text(
                '${preferredTier.shortLabel} unavailable',
                style: textTheme.labelSmall?.copyWith(
                  fontSize: 10,
                  color: colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  bool _isLowerQuality(QualityTier actual, QualityTier preferred) {
    // Define quality order (higher index = higher quality)
    const qualityOrder = [
      QualityTier.low,
      QualityTier.high,
      QualityTier.lossless,
      QualityTier.hiResLossless,
    ];
    return qualityOrder.indexOf(actual) < qualityOrder.indexOf(preferred);
  }

  bool get _isLossless {
    if (manifest == null) return false;
    final tier = QualityTier.fromApiValue(manifest!.qualityTier);
    return tier?.isLossless ?? false;
  }

  String _buildLabel() {
    if (manifest == null) return 'UNKNOWN';

    final tier = QualityTier.fromApiValue(manifest!.qualityTier);
    final codec = manifest!.codec?.toUpperCase() ?? tier?.codec ?? '';
    final bitDepth = manifest!.bitDepth;
    final sampleRate = manifest!.sampleRate;

    if (bitDepth != null && sampleRate != null) {
      final sampleRateKhz = sampleRate / 1000;
      final srLabel = sampleRateKhz == sampleRateKhz.roundToDouble()
          ? sampleRateKhz.round().toString()
          : sampleRateKhz.toStringAsFixed(1);
      return '$codec $bitDepth/$srLabel';
    }

    if (tier?.bitrateKbps != null) {
      return '$codec ${tier!.bitrateKbps}';
    }

    return tier?.shortLabel ?? codec;
  }
}
