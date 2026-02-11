import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:bitperfect/core/constants/quality_tiers.dart';
import 'package:bitperfect/features/player/domain/playback_state.dart';
import 'package:bitperfect/features/player/domain/stream_manifest.dart';
import 'package:bitperfect/shared/widgets/cover_art_image.dart';

import 'audio_player_provider.dart';

/// A persistent mini player bar that sits at the bottom of the screen.
///
/// Shows a compact view of the currently playing track with artwork, title,
/// artist, a play/pause button, and a thin progress bar. Tapping opens the
/// full-screen [NowPlayingPage].
///
/// Only visible when a track is loaded (`playerState.currentTrack != null`).
class MiniPlayer extends ConsumerWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Only rebuild when track presence changes (null vs non-null).
    final hasTrack = ref.watch(
      playerStateProvider.select((s) => s.currentTrack != null),
    );

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, animation) {
        return SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 1),
            end: Offset.zero,
          ).animate(animation),
          child: FadeTransition(opacity: animation, child: child),
        );
      },
      child: hasTrack
          ? const _MiniPlayerContent(key: ValueKey('mini-player-visible'))
          : const SizedBox.shrink(key: ValueKey('mini-player-hidden')),
    );
  }
}

// ---------------------------------------------------------------------------
// MiniPlayer content
// ---------------------------------------------------------------------------

class _MiniPlayerContent extends ConsumerWidget {
  const _MiniPlayerContent({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    // Selective watches — avoid rebuilding on buffer position changes.
    final track = ref.watch(playerStateProvider.select((s) => s.currentTrack));

    // Defensive null check - parent widget checks hasTrack but this guards
    // against race conditions during state transitions.
    if (track == null) {
      return const SizedBox.shrink();
    }
    final isPlaying = ref.watch(
      playerStateProvider.select((s) => s.status == PlaybackState.playing),
    );
    final progress = ref.watch(playerStateProvider.select((s) => s.progress));
    final manifest = ref.watch(playerStateProvider.select((s) => s.manifest));

    return Material(
      color: colorScheme.surfaceContainer,
      child: InkWell(
        onTap: () => context.push('/now-playing'),
        child: Container(
          height: 64,
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(color: colorScheme.outlineVariant, width: 0.5),
            ),
          ),
          child: Column(
            children: [
              // Main content row
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    children: [
                      // -- Artwork (48x48 with rounded corners) -----------------
                      CoverArtImage(
                        coverArtId: track.coverArtId,
                        size: 48,
                        borderRadius: 8,
                      ),
                      const SizedBox(width: 12),

                      // -- Title + artist ----------------------------------------
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              track.title,
                              style: textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 1),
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

                      // Quality badge for audiophiles
                      if (manifest != null) ...[
                        _MiniQualityBadge(manifest: manifest),
                        const SizedBox(width: 4),
                      ],

                      // -- Transport controls: skip prev, play/pause, skip next ----
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(
                              Icons.skip_previous_rounded,
                              size: 24,
                            ),
                            onPressed: () {
                              ref
                                  .read(playerStateProvider.notifier)
                                  .skipToPrevious();
                            },
                            tooltip: 'Previous',
                            visualDensity: VisualDensity.compact,
                          ),
                          IconButton(
                            icon: Icon(
                              isPlaying
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              size: 28,
                            ),
                            onPressed: () {
                              if (isPlaying) {
                                ref.read(playerStateProvider.notifier).pause();
                              } else {
                                ref.read(playerStateProvider.notifier).resume();
                              }
                            },
                            tooltip: isPlaying ? 'Pause' : 'Play',
                          ),
                          IconButton(
                            icon: const Icon(Icons.skip_next_rounded, size: 24),
                            onPressed: () {
                              ref
                                  .read(playerStateProvider.notifier)
                                  .skipToNext();
                            },
                            tooltip: 'Next',
                            visualDensity: VisualDensity.compact,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              // -- Thin progress bar at the very bottom -------------------------
              RepaintBoundary(
                child: SizedBox(
                  height: 2,
                  child: LinearProgressIndicator(
                    value: progress,
                    backgroundColor: Colors.transparent,
                    color: colorScheme.primary,
                  ),
                ),
              ),
            ],
          ), // Column
        ), // Container
      ), // InkWell
    ); // Material
  }
}

// ---------------------------------------------------------------------------
// Quality badge widget
// ---------------------------------------------------------------------------

class _MiniQualityBadge extends StatelessWidget {
  const _MiniQualityBadge({required this.manifest});

  final StreamManifest manifest;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final tier = QualityTier.fromApiValue(manifest.qualityTier);
    final isLossless = tier?.isLossless ?? false;

    final label = tier?.shortLabel ?? '';
    final semanticLabel = isLossless
        ? 'Lossless quality'
        : 'Audio quality: $label';

    return Semantics(
      label: semanticLabel,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        decoration: BoxDecoration(
          color: isLossless
              ? const Color(0xFFFFD54F).withValues(alpha: 0.2)
              : colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 9,
            fontWeight: FontWeight.w600,
            color: isLossless
                ? const Color(0xFFFFD54F)
                : colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}
