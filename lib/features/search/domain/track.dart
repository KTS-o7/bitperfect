import 'artist.dart';

/// Represents a single music track.
///
/// Tracks are the primary result type for the track-search endpoint and can
/// also appear inside album detail responses.
class Track {
  const Track({
    required this.id,
    required this.title,
    required this.duration,
    required this.artists,
    this.albumTitle,
    this.albumId,
    this.coverArtId,
    this.trackNumber,
    this.explicit = false,
    this.audioQuality,
  });

  /// Unique track identifier.
  final int id;

  /// Track title (e.g. "One More Time").
  final String title;

  /// Duration of the track in seconds.
  final int duration;

  /// List of contributing artists. The first entry is the primary/main artist.
  final List<Artist> artists;

  /// Title of the album this track belongs to.
  final String? albumTitle;

  /// Identifier of the parent album.
  final int? albumId;

  /// UUID of the album cover art on the image CDN.
  final String? coverArtId;

  /// Track number within its disc/volume.
  final int? trackNumber;

  /// Whether the track is flagged as explicit.
  final bool explicit;

  /// Audio quality tier (e.g. `LOSSLESS`, `HI_RES_LOSSLESS`).
  final String? audioQuality;

  // ---------------------------------------------------------------------------
  // Computed helpers
  // ---------------------------------------------------------------------------

  /// Name of the primary (first) artist, or `'Unknown Artist'` if the artist
  /// list is empty.
  String get primaryArtist =>
      artists.isNotEmpty ? artists.first.name : 'Unknown Artist';

  /// Human-readable duration formatted as `m:ss` (e.g. `5:20`).
  String get formattedDuration {
    final minutes = duration ~/ 60;
    final seconds = duration % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  // ---------------------------------------------------------------------------
  // JSON serialisation
  // ---------------------------------------------------------------------------

  /// Parses a [Track] from a JSON map returned by the API.
  ///
  /// Expected shape matches the objects inside `data.items` of the track-search
  /// response. The nested `artist` (singular) field is ignored in favour of the
  /// richer `artists` array.
  factory Track.fromJson(Map<String, dynamic> json) {
    // Parse the artists array.
    final artistsList = <Artist>[];
    final rawArtists = json['artists'] as List<dynamic>?;
    if (rawArtists != null) {
      for (final a in rawArtists) {
        artistsList.add(Artist.fromJson(a as Map<String, dynamic>));
      }
    }

    // Parse the inline album reference.
    final albumJson = json['album'] as Map<String, dynamic>?;

    return Track(
      id: json['id'] as int,
      title: json['title'] as String,
      duration: json['duration'] as int,
      artists: artistsList,
      albumTitle: albumJson?['title'] as String?,
      albumId: albumJson?['id'] as int?,
      coverArtId: albumJson?['cover'] as String?,
      trackNumber: json['trackNumber'] as int?,
      explicit: (json['explicit'] as bool?) ?? false,
      audioQuality: json['audioQuality'] as String?,
    );
  }

  /// Serialises this track to a JSON-compatible map.
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'duration': duration,
      'artists': artists.map((a) => a.toJson()).toList(),
      if (albumTitle != null || albumId != null || coverArtId != null)
        'album': {
          if (albumId != null) 'id': albumId,
          if (albumTitle != null) 'title': albumTitle,
          if (coverArtId != null) 'cover': coverArtId,
        },
      if (trackNumber != null) 'trackNumber': trackNumber,
      'explicit': explicit,
      if (audioQuality != null) 'audioQuality': audioQuality,
    };
  }

  // ---------------------------------------------------------------------------
  // Equality & debugging
  // ---------------------------------------------------------------------------

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Track && runtimeType == other.runtimeType && id == other.id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() =>
      'Track(id: $id, title: $title, artist: $primaryArtist)';
}
