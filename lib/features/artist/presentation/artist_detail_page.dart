import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shimmer/shimmer.dart';

import 'package:bitperfect/core/utils/image_url_builder.dart';
import 'package:bitperfect/features/artist/presentation/artist_providers.dart';
import 'package:bitperfect/features/player/presentation/audio_player_provider.dart';
import 'package:bitperfect/features/search/presentation/widgets/track_tile.dart';

/// Artist detail page with large image, metadata, and "Play Radio" button.
class ArtistDetailPage extends ConsumerWidget {
  const ArtistDetailPage({super.key, required this.artistId});

  final int artistId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detailAsync = ref.watch(artistDetailProvider(artistId));
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      body: detailAsync.when(
        loading: () => const _ArtistDetailShimmer(),
        error: (error, _) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.error_outline, size: 48, color: colorScheme.error),
              const SizedBox(height: 16),
              Text('Failed to load artist'),
              const SizedBox(height: 8),
              FilledButton.tonal(
                onPressed: () => ref.invalidate(artistDetailProvider(artistId)),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
        data: (detail) {
          final artist = detail.artist;
          final imageUrl = buildCoverArtUrl(artist.pictureId, size: 750);
          final mixId = detail.artistMixId;

          return CustomScrollView(
            slivers: [
              // -- SliverAppBar with artist image --
              SliverAppBar(
                expandedHeight: 300,
                pinned: true,
                flexibleSpace: FlexibleSpaceBar(
                  title: Text(
                    artist.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      shadows: [Shadow(blurRadius: 8, color: Colors.black54)],
                    ),
                  ),
                  background: imageUrl != null
                      ? CachedNetworkImage(
                          imageUrl: imageUrl,
                          fit: BoxFit.cover,
                          color: Colors.black.withValues(alpha: 0.3),
                          colorBlendMode: BlendMode.darken,
                        )
                      : Container(
                          color: colorScheme.primaryContainer,
                          child: Icon(
                            Icons.person_rounded,
                            size: 120,
                            color: colorScheme.onPrimaryContainer,
                          ),
                        ),
                ),
              ),

              // -- Artist metadata cards --
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Popularity
                      if (artist.popularity != null && artist.popularity! > 0)
                        _InfoChip(
                          icon: Icons.trending_up_rounded,
                          label: 'Popularity: ${artist.popularity}%',
                        ),
                      const SizedBox(height: 8),
                      // Artist types
                      if (detail.artistTypes != null &&
                          detail.artistTypes!.isNotEmpty)
                        _InfoChip(
                          icon: Icons.category_rounded,
                          label: detail.artistTypes!
                              .map(_capitalize)
                              .join(', '),
                        ),
                      const SizedBox(height: 16),
                      // Play Radio button
                      if (mixId != null) _PlayArtistRadioButton(mixId: mixId),
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
              ),

              // -- Mix tracks (if loaded) --
              if (mixId != null) _ArtistMixTrackList(mixId: mixId),

              // Bottom padding for mini player
              const SliverPadding(padding: EdgeInsets.only(bottom: 80)),
            ],
          );
        },
      ),
    );
  }

  String _capitalize(String s) {
    return s
        .replaceAll('_', ' ')
        .toLowerCase()
        .split(' ')
        .map(
          (w) => w.isNotEmpty ? '${w[0].toUpperCase()}${w.substring(1)}' : '',
        )
        .join(' ');
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Row(
      children: [
        Icon(icon, size: 18, color: colorScheme.primary),
        const SizedBox(width: 8),
        Text(
          label,
          style: textTheme.bodyMedium?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

/// Button to play artist radio with loading state.
class _PlayArtistRadioButton extends ConsumerStatefulWidget {
  const _PlayArtistRadioButton({required this.mixId});

  final String mixId;

  @override
  ConsumerState<_PlayArtistRadioButton> createState() =>
      _PlayArtistRadioButtonState();
}

class _PlayArtistRadioButtonState
    extends ConsumerState<_PlayArtistRadioButton> {
  bool _isLoading = false;

  Future<void> _playArtistRadio() async {
    if (_isLoading) return;

    setState(() => _isLoading = true);

    try {
      final tracks = await ref.read(artistMixProvider(widget.mixId).future);
      if (tracks.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('No tracks available for artist radio'),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
        return;
      }

      ref.read(queueProvider.notifier).playAll(tracks);
      final queue = ref.read(queueProvider);
      if (queue.isNotEmpty) {
        ref
            .read(playerStateProvider.notifier)
            .playFromQueue(queue.first.queueId);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to load artist radio'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      debugPrint('[BitPerfect] Failed to play artist radio: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: FilledButton.icon(
        onPressed: _isLoading ? null : _playArtistRadio,
        icon: _isLoading
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white70,
                ),
              )
            : const Icon(Icons.play_arrow_rounded),
        label: Text(_isLoading ? 'Loading...' : 'Play Artist Radio'),
      ),
    );
  }
}

/// Shimmer loading skeleton for the artist detail page.
class _ArtistDetailShimmer extends StatelessWidget {
  const _ArtistDetailShimmer();

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final baseColor = colorScheme.surfaceContainerHigh;
    final highlightColor = colorScheme.surfaceContainerHighest;

    return Scaffold(
      body: CustomScrollView(
        physics: const NeverScrollableScrollPhysics(),
        slivers: [
          // Shimmer app bar
          SliverAppBar(
            expandedHeight: 300,
            pinned: true,
            flexibleSpace: FlexibleSpaceBar(
              background: Container(color: baseColor),
            ),
          ),

          // Shimmer metadata section
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Shimmer.fromColors(
                baseColor: baseColor,
                highlightColor: highlightColor,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Popularity chip placeholder
                    Container(
                      width: 140,
                      height: 20,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    const SizedBox(height: 8),
                    // Artist types chip placeholder
                    Container(
                      width: 180,
                      height: 20,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    const SizedBox(height: 16),
                    // Play button placeholder
                    Container(
                      width: double.infinity,
                      height: 44,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(22),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),
          ),

          // Shimmer track list
          SliverList.builder(
            itemCount: 8,
            itemBuilder: (context, index) {
              return Shimmer.fromColors(
                baseColor: baseColor,
                highlightColor: highlightColor,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: Row(
                    children: [
                      // Album art placeholder
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(6),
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
                              width: 100,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ],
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

/// Displays the artist mix tracks if the mix provider has data.
class _ArtistMixTrackList extends ConsumerWidget {
  const _ArtistMixTrackList({required this.mixId});

  final String mixId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mixAsync = ref.watch(artistMixProvider(mixId));
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;

    return mixAsync.when(
      loading: () => const SliverToBoxAdapter(
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(32),
            child: CircularProgressIndicator(),
          ),
        ),
      ),
      error: (error, stack) => SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Icon(Icons.error_outline, color: colorScheme.error),
              const SizedBox(height: 8),
              Text('Could not load artist mix', style: textTheme.bodyMedium),
              TextButton(
                onPressed: () => ref.invalidate(artistMixProvider(mixId)),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      ),
      data: (tracks) {
        if (tracks.isEmpty) {
          return const SliverToBoxAdapter(child: SizedBox.shrink());
        }
        return SliverList(
          delegate: SliverChildBuilderDelegate(
            (context, index) {
              if (index == 0) {
                return Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Text(
                    'Artist Radio',
                    style: textTheme.titleSmall?.copyWith(
                      color: colorScheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                );
              }
              final track = tracks[index - 1];
              return TrackTile(
                track: track,
                onTap: () {
                  ref.read(playerStateProvider.notifier).play(track);
                },
              );
            },
            childCount: tracks.length + 1, // +1 for header
          ),
        );
      },
    );
  }
}
