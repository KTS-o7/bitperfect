import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:bitperfect/features/library/presentation/favorites_providers.dart';
import 'package:bitperfect/features/library/presentation/widgets/jump_back_in.dart';
import 'package:bitperfect/features/player/presentation/audio_player_provider.dart';
import 'package:bitperfect/features/search/presentation/widgets/track_tile.dart';

/// Page displaying the user's favorited tracks with play/shuffle actions.
class FavoritesPage extends ConsumerWidget {
  const FavoritesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final favState = ref.watch(favoritesProvider);
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Favorites'),
        centerTitle: true,
        actions: [
          if (favState.tracks.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.shuffle_rounded),
              tooltip: 'Shuffle All',
              onPressed: () {
                ref
                    .read(queueProvider.notifier)
                    .playAll(favState.tracks, shuffle: true);
                if (favState.tracks.isNotEmpty) {
                  final queue = ref.read(queueProvider);
                  if (queue.isNotEmpty) {
                    ref
                        .read(playerStateProvider.notifier)
                        .playFromQueue(queue.first.queueId);
                  }
                }
              },
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.read(favoritesProvider.notifier).refresh(),
        child: favState.tracks.isEmpty
            ? ListView(
                // Use ListView for pull-to-refresh on empty state
                children: [
                  SizedBox(
                    height: MediaQuery.of(context).size.height * 0.6,
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.favorite_border_rounded,
                            size: 64,
                            color: colorScheme.onSurfaceVariant.withValues(
                              alpha: 0.4,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'No favorites yet',
                            style: textTheme.titleMedium?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Tap the heart icon on any track to save it',
                            style: textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              )
            : CustomScrollView(
                slivers: [
                  // Jump Back In section at the top
                  const SliverToBoxAdapter(child: JumpBackIn()),
                  // Favorites header
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                      child: Text(
                        'YOUR FAVORITES',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 1.2,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                  // Favorites list
                  SliverFixedExtentList(
                    itemExtent: 64,
                    delegate: SliverChildBuilderDelegate((context, index) {
                      final track = favState.tracks[index];
                      return TrackTile(
                        track: track,
                        onTap: () {
                          ref.read(playerStateProvider.notifier).play(track);
                        },
                        trailing: IconButton(
                          icon: const Icon(
                            Icons.favorite_rounded,
                            color: Colors.red,
                          ),
                          onPressed: () async {
                            HapticFeedback.selectionClick();
                            final success = await ref
                                .read(favoritesProvider.notifier)
                                .toggle(track);
                            if (!success && context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Failed to remove from favorites',
                                  ),
                                  behavior: SnackBarBehavior.floating,
                                  duration: Duration(seconds: 2),
                                ),
                              );
                            }
                          },
                        ),
                      );
                    }, childCount: favState.tracks.length),
                  ),
                  // Bottom padding
                  const SliverPadding(padding: EdgeInsets.only(bottom: 80)),
                ],
              ),
      ), // RefreshIndicator
    );
  }
}
