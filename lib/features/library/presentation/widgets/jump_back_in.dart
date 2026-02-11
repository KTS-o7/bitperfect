import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:bitperfect/features/library/presentation/history_providers.dart';
import 'package:bitperfect/shared/widgets/cover_art_image.dart';

/// A horizontal scroll row showing recently played albums and artists.
///
/// Tapping an item navigates to the album or artist detail page.
class JumpBackIn extends ConsumerWidget {
  const JumpBackIn({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(historyProvider);

    if (entries.isEmpty) {
      return const SizedBox.shrink();
    }

    // Extract unique albums from history (max 10)
    final seenAlbumIds = <int>{};
    final recentAlbums = <_JumpBackInItem>[];

    for (final entry in entries) {
      final track = entry.track;
      if (track.albumId != null && !seenAlbumIds.contains(track.albumId)) {
        seenAlbumIds.add(track.albumId!);
        recentAlbums.add(
          _JumpBackInItem(
            id: track.albumId!,
            title: track.albumTitle ?? 'Unknown Album',
            subtitle: track.primaryArtist,
            coverArtId: track.coverArtId,
            type: _ItemType.album,
          ),
        );
        if (recentAlbums.length >= 10) break;
      }
    }

    if (recentAlbums.isEmpty) {
      return const SizedBox.shrink();
    }

    final colorScheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          child: Text(
            'JUMP BACK IN',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.2,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        SizedBox(
          height: 148,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            itemCount: recentAlbums.length,
            itemBuilder: (context, index) {
              final item = recentAlbums[index];
              return _JumpBackInCard(item: item);
            },
          ),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

enum _ItemType { album }

class _JumpBackInItem {
  const _JumpBackInItem({
    required this.id,
    required this.title,
    required this.subtitle,
    this.coverArtId,
    required this.type,
  });

  final int id;
  final String title;
  final String subtitle;
  final String? coverArtId;
  final _ItemType type;
}

class _JumpBackInCard extends StatelessWidget {
  const _JumpBackInCard({required this.item});

  final _JumpBackInItem item;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          // Currently only albums are supported
          context.push('/album/${item.id}');
        },
        borderRadius: BorderRadius.circular(8),
        child: Container(
          width: 100,
          margin: const EdgeInsets.symmetric(horizontal: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Cover art
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: item.coverArtId != null
                    ? CoverArtImage(coverArtId: item.coverArtId!, size: 100)
                    : Container(
                        width: 100,
                        height: 100,
                        color: colorScheme.surfaceContainerHighest,
                        child: Icon(
                          Icons.album,
                          size: 40,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
              ),
              const SizedBox(height: 8),
              // Title
              Text(
                item.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
              // Subtitle
              Text(
                item.subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
