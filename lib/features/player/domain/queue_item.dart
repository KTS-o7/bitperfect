import 'package:bitperfect/features/player/domain/stream_manifest.dart';
import 'package:bitperfect/features/search/domain/track.dart';

/// A single entry in the playback queue.
///
/// Each queue item wraps a [Track] with an optional pre-resolved
/// [StreamManifest]. The manifest may be `null` if the stream URL hasn't been
/// fetched yet, or expired if enough time has passed since resolution.
class QueueItem {
  QueueItem({
    required this.track,
    this.manifest,
    String? queueId,
  }) : queueId = queueId ??
            '${DateTime.now().microsecondsSinceEpoch}_${track.id}';

  /// Unique identifier for this queue entry.
  ///
  /// Generated from the current timestamp and track ID to ensure uniqueness
  /// even when the same track appears multiple times in the queue.
  final String queueId;

  /// The track associated with this queue entry.
  final Track track;

  /// The resolved stream manifest, or `null` if not yet resolved.
  ///
  /// Use [isResolved] and [isExpired] to determine whether this item is
  /// ready for playback.
  StreamManifest? manifest;

  /// Whether the stream URL has been resolved for this item.
  bool get isResolved => manifest != null;

  /// Whether this item's manifest is missing or has expired.
  ///
  /// Returns `true` when the manifest is `null` (not yet resolved) or when
  /// the manifest's stream URL has expired.
  bool get isExpired => manifest?.isExpired ?? true;

  // ---------------------------------------------------------------------------
  // Copy-with
  // ---------------------------------------------------------------------------

  /// Returns a copy of this queue item with the given fields replaced.
  QueueItem copyWith({
    StreamManifest? manifest,
    bool clearManifest = false,
  }) {
    return QueueItem(
      track: track,
      manifest: clearManifest ? null : (manifest ?? this.manifest),
      queueId: queueId,
    );
  }

  // ---------------------------------------------------------------------------
  // Equality & debugging
  // ---------------------------------------------------------------------------

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is QueueItem &&
          runtimeType == other.runtimeType &&
          queueId == other.queueId;

  @override
  int get hashCode => queueId.hashCode;

  @override
  String toString() =>
      'QueueItem(queueId: $queueId, track: ${track.title}, '
      'resolved: $isResolved, expired: $isExpired)';
}
