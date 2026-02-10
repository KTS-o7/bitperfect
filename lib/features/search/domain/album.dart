/// Represents a music album.
///
/// Returned as a search result from the album search endpoint, and also
/// referenced inline within [Track] objects.
class Album {
  const Album({
    required this.id,
    required this.title,
    this.artistName,
    this.artistId,
    this.coverArtId,
    this.numberOfTracks = 0,
    this.releaseDate,
    this.duration,
    this.audioQuality,
    this.explicit = false,
  });

  /// Unique album identifier.
  final int id;

  /// Album title (e.g. "Discovery").
  final String title;

  /// Primary artist display name.
  final String? artistName;

  /// Primary artist identifier.
  final int? artistId;

  /// UUID of the album cover art on the image CDN.
  ///
  /// The raw value from the API uses dashes (`xxxxxxxx-xxxx-...`). To build
  /// the actual image URL the dashes must be replaced with `/` and appended to
  /// the image base URL with a size suffix.
  final String? coverArtId;

  /// Total number of tracks on the album.
  final int numberOfTracks;

  /// Release date in ISO 8601 format (`yyyy-MM-dd`).
  final String? releaseDate;

  /// Total album duration in seconds.
  final int? duration;

  /// Audio quality tier (e.g. `LOSSLESS`, `HI_RES_LOSSLESS`).
  final String? audioQuality;

  /// Whether the album is flagged as explicit.
  final bool explicit;

  // ---------------------------------------------------------------------------
  // JSON serialisation
  // ---------------------------------------------------------------------------

  /// Parses an [Album] from a JSON map returned by the search API.
  ///
  /// Handles both the full album search response shape and the inline album
  /// reference found inside track objects (`album.title`, `album.cover`, etc.).
  factory Album.fromJson(Map<String, dynamic> json) {
    // The primary artist can be a nested object or absent.
    final artistJson = json['artist'] as Map<String, dynamic>?;

    // Handle both int and num for numeric fields (API may return either)
    int parseId(dynamic value) {
      if (value == null) return 0;
      if (value is int) return value;
      if (value is num) return value.toInt();
      return 0;
    }

    int? parseNullableId(dynamic value) {
      if (value == null) return null;
      if (value is int) return value;
      if (value is num) return value.toInt();
      return null;
    }

    return Album(
      id: parseId(json['id']),
      title: json['title']?.toString() ?? 'Unknown Album',
      artistName: artistJson?['name']?.toString(),
      artistId: parseNullableId(artistJson?['id']),
      coverArtId: json['cover']?.toString(),
      numberOfTracks: parseId(json['numberOfTracks']),
      releaseDate: json['releaseDate']?.toString(),
      duration: parseNullableId(json['duration']),
      audioQuality: json['audioQuality']?.toString(),
      explicit: (json['explicit'] as bool?) ?? false,
    );
  }

  /// Serialises this album to a JSON-compatible map.
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      if (artistName != null || artistId != null)
        'artist': {
          if (artistId != null) 'id': artistId,
          if (artistName != null) 'name': artistName,
        },
      if (coverArtId != null) 'cover': coverArtId,
      'numberOfTracks': numberOfTracks,
      if (releaseDate != null) 'releaseDate': releaseDate,
      if (duration != null) 'duration': duration,
      if (audioQuality != null) 'audioQuality': audioQuality,
      'explicit': explicit,
    };
  }

  // ---------------------------------------------------------------------------
  // Equality & debugging
  // ---------------------------------------------------------------------------

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Album && runtimeType == other.runtimeType && id == other.id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'Album(id: $id, title: $title)';
}
