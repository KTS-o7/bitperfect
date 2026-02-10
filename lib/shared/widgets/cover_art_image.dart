import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import 'package:bitperfect/core/utils/image_url_builder.dart';

/// A reusable widget that displays album/track cover art from a Tidal CDN
/// cover-art identifier.
///
/// If [coverArtId] is null or empty, a placeholder icon is shown instead.
class CoverArtImage extends StatelessWidget {
  const CoverArtImage({
    super.key,
    required this.coverArtId,
    this.size = 48,
    this.borderRadius = 6,
    this.fit = BoxFit.cover,
  });

  /// The Tidal cover art UUID. Dashes are converted to path separators
  /// internally via [buildCoverArtUrl].
  final String? coverArtId;

  /// Width and height of the image widget (square).
  final double size;

  /// Corner radius applied to the image.
  final double borderRadius;

  /// How the image should be inscribed into the box.
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final url = buildCoverArtUrl(
      coverArtId,
      size: nearestCoverArtSize(size.toInt()),
    );

    final colorScheme = Theme.of(context).colorScheme;

    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: SizedBox(
        width: size,
        height: size,
        child: url != null
            ? CachedNetworkImage(
                imageUrl: url,
                fit: fit,
                memCacheWidth: (size * MediaQuery.devicePixelRatioOf(context))
                    .toInt(),
                memCacheHeight: (size * MediaQuery.devicePixelRatioOf(context))
                    .toInt(),
                placeholder: (context, url) => _Placeholder(
                  size: size,
                  color: colorScheme.surfaceContainerHigh,
                ),
                errorWidget: (context, url, error) => _Placeholder(
                  size: size,
                  color: colorScheme.surfaceContainerHigh,
                  icon: Icons.broken_image_outlined,
                ),
              )
            : _Placeholder(size: size, color: colorScheme.surfaceContainerHigh),
      ),
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder({
    required this.size,
    required this.color,
    this.icon = Icons.album_outlined,
  });

  final double size;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      color: color,
      child: Icon(
        icon,
        size: size * 0.5,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    );
  }
}
