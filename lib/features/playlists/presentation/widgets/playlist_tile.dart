import 'package:flutter/material.dart';
import 'package:timeago/timeago.dart' as timeago;

import 'package:bitperfect/features/playlists/data/playlist.dart';
import 'package:bitperfect/shared/widgets/cover_art_image.dart';

/// A list tile displaying a playlist with cover art mosaic and metadata.
class PlaylistTile extends StatelessWidget {
  const PlaylistTile({
    super.key,
    required this.playlist,
    required this.onTap,
    this.onLongPress,
  });

  final Playlist playlist;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return ListTile(
      onTap: onTap,
      onLongPress: onLongPress,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: _PlaylistCover(playlist: playlist),
      title: Text(
        playlist.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w500),
      ),
      subtitle: Text(
        '${playlist.trackCount} ${playlist.trackCount == 1 ? 'track' : 'tracks'} · Updated ${timeago.format(playlist.updatedAt)}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: textTheme.bodySmall?.copyWith(
          color: colorScheme.onSurfaceVariant,
        ),
      ),
      trailing: Icon(
        Icons.chevron_right_rounded,
        color: colorScheme.onSurfaceVariant,
      ),
    );
  }
}

/// Cover art widget showing a mosaic of up to 4 album covers or a placeholder.
class _PlaylistCover extends StatelessWidget {
  const _PlaylistCover({required this.playlist});

  final Playlist playlist;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final coverArtIds = playlist.mosaicCoverArtIds;

    if (coverArtIds.isEmpty) {
      return Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(
          Icons.queue_music_rounded,
          color: colorScheme.onSurfaceVariant,
          size: 28,
        ),
      );
    }

    if (coverArtIds.length == 1) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: CoverArtImage(coverArtId: coverArtIds[0], size: 56),
      );
    }

    // Mosaic of 2-4 covers
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: SizedBox(
        width: 56,
        height: 56,
        child: _buildMosaic(coverArtIds, colorScheme),
      ),
    );
  }

  Widget _buildMosaic(List<String> ids, ColorScheme colorScheme) {
    // Pad to 4 if needed
    while (ids.length < 4) {
      ids.add(ids[ids.length % ids.length]);
    }

    return Column(
      children: [
        Expanded(
          child: Row(
            children: [
              Expanded(child: CoverArtImage(coverArtId: ids[0], size: 28)),
              Expanded(child: CoverArtImage(coverArtId: ids[1], size: 28)),
            ],
          ),
        ),
        Expanded(
          child: Row(
            children: [
              Expanded(child: CoverArtImage(coverArtId: ids[2], size: 28)),
              Expanded(child: CoverArtImage(coverArtId: ids[3], size: 28)),
            ],
          ),
        ),
      ],
    );
  }
}
