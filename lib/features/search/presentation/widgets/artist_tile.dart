import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import 'package:bitperfect/core/utils/image_url_builder.dart';
import 'package:bitperfect/features/search/domain/artist.dart';

/// A list-tile widget that displays a single [Artist] search result.
///
/// Shows a circular avatar with the artist picture, artist name, and optional
/// popularity or role information as a subtitle.
class ArtistTile extends StatelessWidget {
  const ArtistTile({super.key, required this.artist, this.onTap});

  /// The artist to display.
  final Artist artist;

  /// Called when the tile is tapped.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            // -- Circular artist avatar ---------------------------------------
            _ArtistAvatar(
              pictureId: artist.pictureId,
              name: artist.name,
              colorScheme: colorScheme,
              textTheme: textTheme,
            ),
            const SizedBox(width: 12),

            // -- Name + subtitle ----------------------------------------------
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    artist.name,
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (_subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      _subtitle!,
                      style: textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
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

  /// Builds a subtitle from popularity and/or roles.
  String? get _subtitle {
    final parts = <String>[];

    // Popularity indicator
    if (artist.popularity != null && artist.popularity! > 0) {
      parts.add('Popularity: ${artist.popularity}%');
    }

    // Roles (capitalised, deduplicated)
    if (artist.roles != null && artist.roles!.isNotEmpty) {
      final displayRoles = artist.roles!
          .map(_capitaliseRole)
          .toSet()
          .take(3)
          .join(', ');
      parts.add(displayRoles);
    }

    if (parts.isEmpty) {
      parts.add('Artist');
    }

    return parts.join(' \u00B7 ');
  }

  /// Converts a role string like 'MAIN_ARTIST' into 'Main Artist'.
  String _capitaliseRole(String role) {
    return role
        .replaceAll('_', ' ')
        .toLowerCase()
        .split(' ')
        .map(
          (w) => w.isNotEmpty ? '${w[0].toUpperCase()}${w.substring(1)}' : '',
        )
        .join(' ');
  }
}

// ---------------------------------------------------------------------------
// Circular artist avatar
// ---------------------------------------------------------------------------

class _ArtistAvatar extends StatelessWidget {
  const _ArtistAvatar({
    required this.pictureId,
    required this.name,
    required this.colorScheme,
    required this.textTheme,
  });

  final String? pictureId;
  final String name;
  final ColorScheme colorScheme;
  final TextTheme textTheme;

  /// Avatar diameter in logical pixels (radius 24 * 2).
  static const double _avatarSize = 48;

  @override
  Widget build(BuildContext context) {
    final imageUrl = buildCoverArtUrl(pictureId, size: CoverArtSize.small);
    final initial = name.isNotEmpty ? name[0].toUpperCase() : '?';
    final cacheSize = (_avatarSize * MediaQuery.devicePixelRatioOf(context))
        .toInt();

    if (imageUrl != null) {
      return CachedNetworkImage(
        imageUrl: imageUrl,
        memCacheWidth: cacheSize,
        memCacheHeight: cacheSize,
        imageBuilder: (_, imageProvider) =>
            CircleAvatar(radius: 24, backgroundImage: imageProvider),
        placeholder: (context, url) => _FallbackAvatar(
          initial: initial,
          colorScheme: colorScheme,
          textTheme: textTheme,
        ),
        errorWidget: (context, url, error) => _FallbackAvatar(
          initial: initial,
          colorScheme: colorScheme,
          textTheme: textTheme,
        ),
      );
    }

    return _FallbackAvatar(
      initial: initial,
      colorScheme: colorScheme,
      textTheme: textTheme,
    );
  }
}

class _FallbackAvatar extends StatelessWidget {
  const _FallbackAvatar({
    required this.initial,
    required this.colorScheme,
    required this.textTheme,
  });

  final String initial;
  final ColorScheme colorScheme;
  final TextTheme textTheme;

  @override
  Widget build(BuildContext context) {
    return CircleAvatar(
      radius: 24,
      backgroundColor: colorScheme.primaryContainer,
      child: Text(
        initial,
        style: textTheme.titleSmall?.copyWith(
          color: colorScheme.onPrimaryContainer,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
