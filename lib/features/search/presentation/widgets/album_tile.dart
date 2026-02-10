import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:bitperfect/features/search/domain/album.dart';
import 'package:bitperfect/shared/widgets/cover_art_image.dart';

/// A list-tile widget that displays a single [Album] search result.
///
/// Shows cover art, album title, artist name, track count, and release year.
/// Tapping navigates to the album detail page via GoRouter.
class AlbumTile extends StatelessWidget {
  const AlbumTile({
    super.key,
    required this.album,
    this.onTap,
  });

  /// The album to display.
  final Album album;

  /// Optional override callback. If null, the default behaviour navigates to
  /// the album detail route.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return InkWell(
      onTap: onTap ?? () => context.push('/album/${album.id}'),
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            // -- Cover art with Hero animation --------------------------------
            Hero(
              tag: 'album-cover-${album.id}',
              child: CoverArtImage(
                coverArtId: album.coverArtId,
                size: 56,
                borderRadius: 8,
              ),
            ),
            const SizedBox(width: 12),

            // -- Title + subtitle ---------------------------------------------
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    album.title,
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
                      color: colorScheme.onSurfaceVariant,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),

            // -- Trailing chevron ---------------------------------------------
            Icon(
              Icons.chevron_right,
              size: 20,
              color: colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
            ),
          ],
        ),
      ),
    );
  }

  /// Builds the subtitle: "Artist Name . N tracks . YYYY".
  String _buildSubtitle() {
    final parts = <String>[];

    if (album.artistName != null && album.artistName!.isNotEmpty) {
      parts.add(album.artistName!);
    }

    if (album.numberOfTracks > 0) {
      final label = album.numberOfTracks == 1 ? 'track' : 'tracks';
      parts.add('${album.numberOfTracks} $label');
    }

    final year = _releaseYear;
    if (year != null) {
      parts.add(year);
    }

    return parts.join(' \u00B7 ');
  }

  /// Extracts the four-digit year from the release date.
  String? get _releaseYear {
    final date = album.releaseDate;
    if (date == null || date.length < 4) return null;
    return date.substring(0, 4);
  }
}
