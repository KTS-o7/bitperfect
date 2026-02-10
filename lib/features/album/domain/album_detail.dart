import 'package:bitperfect/features/search/domain/album.dart';
import 'package:bitperfect/features/search/domain/track.dart';

/// Represents the full detail of an album including its track list.
///
/// Used by the album detail page to display all tracks alongside the album
/// metadata (cover art, artist, release date, etc.).
class AlbumDetail {
  const AlbumDetail({
    required this.album,
    required this.tracks,
  });

  /// The album metadata (title, artist, cover art, etc.).
  final Album album;

  /// All tracks on this album, ordered by track number.
  final List<Track> tracks;

  // ---------------------------------------------------------------------------
  // Computed helpers
  // ---------------------------------------------------------------------------

  /// Total duration of all tracks in seconds.
  int get totalDurationSeconds =>
      tracks.fold<int>(0, (sum, t) => sum + t.duration);

  /// Human-readable total duration formatted as "Xh Ym" or "Ym".
  String get formattedTotalDuration {
    final total = totalDurationSeconds;
    final hours = total ~/ 3600;
    final minutes = (total % 3600) ~/ 60;
    if (hours > 0) {
      return '${hours}h ${minutes}m';
    }
    return '${minutes}m';
  }

  /// Release year extracted from the album's release date.
  String? get releaseYear {
    final date = album.releaseDate;
    if (date == null || date.length < 4) return null;
    return date.substring(0, 4);
  }

  // ---------------------------------------------------------------------------
  // JSON serialisation
  // ---------------------------------------------------------------------------

  /// Parses an [AlbumDetail] from the JSON map returned by the album detail
  /// API endpoint.
  ///
  /// Expected response shape:
  /// ```json
  /// {
  ///   "id": 12345,
  ///   "title": "Album Title",
  ///   "cover": "uuid-cover-id",
  ///   "artist": { "id": 678, "name": "Artist Name" },
  ///   "artists": [ ... ],
  ///   "numberOfTracks": 12,
  ///   "duration": 3600,
  ///   "releaseDate": "2024-01-15",
  ///   "audioQuality": "HI_RES_LOSSLESS",
  ///   "explicit": false,
  ///   "items": [
  ///     { "item": { ...track fields... }, "type": "track" },
  ///     ...
  ///   ]
  /// }
  /// ```
  factory AlbumDetail.fromJson(Map<String, dynamic> json) {
    // Parse the album metadata from the top-level fields.
    final album = Album.fromJson(json);

    // Parse tracks from the items array.
    final rawItems = json['items'] as List<dynamic>? ?? [];
    final tracks = <Track>[];

    for (final entry in rawItems) {
      final map = entry as Map<String, dynamic>;
      final type = map['type'] as String?;

      // Only process track-type items.
      if (type != 'track') continue;

      final itemJson = map['item'] as Map<String, dynamic>?;
      if (itemJson == null) continue;

      // Inject album context into the track if not already present, so that
      // Track.fromJson can resolve albumTitle, albumId, and coverArtId.
      if (itemJson['album'] == null) {
        itemJson['album'] = {
          'id': json['id'],
          'title': json['title'],
          'cover': json['cover'],
        };
      }

      tracks.add(Track.fromJson(itemJson));
    }

    return AlbumDetail(
      album: album,
      tracks: tracks,
    );
  }

  /// Serialises this [AlbumDetail] to a JSON-compatible map suitable for
  /// caching.
  Map<String, dynamic> toJson() {
    return {
      ...album.toJson(),
      'items': tracks.map((t) {
        return {
          'type': 'track',
          'item': t.toJson(),
        };
      }).toList(),
    };
  }

  // ---------------------------------------------------------------------------
  // Equality & debugging
  // ---------------------------------------------------------------------------

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AlbumDetail &&
          runtimeType == other.runtimeType &&
          album.id == other.album.id;

  @override
  int get hashCode => album.id.hashCode;

  @override
  String toString() =>
      'AlbumDetail(album: ${album.title}, tracks: ${tracks.length})';
}
