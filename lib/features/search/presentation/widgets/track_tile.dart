import 'package:flutter/material.dart';

import 'package:bitperfect/features/search/domain/track.dart';
import 'package:bitperfect/shared/widgets/cover_art_image.dart';

/// A list-tile widget that displays a single [Track] search result.
///
/// Shows cover art, track title, artist/album info, duration, and an optional
/// explicit badge. Supports tap (play) and long-press (context menu) callbacks.
class TrackTile extends StatelessWidget {
  const TrackTile({
    super.key,
    required this.track,
    this.onTap,
    this.onLongPress,
    this.trailing,
  });

  /// The track to display.
  final Track track;

  /// Called when the tile is tapped (typically to start playback).
  final VoidCallback? onTap;

  /// Called when the tile is long-pressed (typically for a context menu).
  final VoidCallback? onLongPress;

  /// Optional trailing widget (e.g. a heart icon for favorites).
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Semantics(
      label: 'Track: ${track.title} by ${track.primaryArtist}',
      button: true,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              // -- Cover art with Hero animation --------------------------------
              Hero(
                tag: 'cover-${track.id}',
                child: CoverArtImage(
                  coverArtId: track.coverArtId,
                  size: 48,
                  borderRadius: 6,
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
                        color: colorScheme.onSurfaceVariant,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),

              // -- Trailing: lossless badge + explicit badge + duration -----------
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(track.formattedDuration, style: textTheme.labelMedium),
                  // Lossless/Hi-Res badge
                  if (track.audioQuality == 'HI_RES' ||
                      track.audioQuality == 'HI_RES_LOSSLESS' ||
                      track.audioQuality == 'LOSSLESS') ...[
                    const SizedBox(height: 2),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFD54F).withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(3),
                        border: Border.all(
                          color: const Color(0xFFFFD54F).withValues(alpha: 0.3),
                          width: 0.5,
                        ),
                      ),
                      child: Text(
                        track.audioQuality == 'HI_RES' ||
                                track.audioQuality == 'HI_RES_LOSSLESS'
                            ? 'HI-RES'
                            : 'LOSSLESS',
                        style: textTheme.labelSmall?.copyWith(
                          fontSize: 8,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFFFFD54F),
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                  ],
                  if (track.explicit) ...[
                    const SizedBox(height: 2),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: colorScheme.onSurfaceVariant.withValues(
                          alpha: 0.15,
                        ),
                        borderRadius: BorderRadius.circular(3),
                      ),
                      child: Text(
                        'E',
                        style: textTheme.labelSmall?.copyWith(
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                          color: colorScheme.onSurfaceVariant,
                          letterSpacing: 0,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              if (trailing != null) ...[const SizedBox(width: 4), trailing!],
            ],
          ), // Row
        ), // Padding
      ), // InkWell
    ); // Semantics
  }

  /// Builds the subtitle string: "Artist Name . Album Title".
  String _buildSubtitle() {
    final parts = <String>[];
    parts.add(track.primaryArtist);
    if (track.albumTitle != null && track.albumTitle!.isNotEmpty) {
      parts.add(track.albumTitle!);
    }
    return parts.join(' \u00B7 ');
  }
}
