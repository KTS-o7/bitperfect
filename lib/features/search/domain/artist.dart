/// Domain model representing a music artist.
///
/// Artists are returned as standalone search results and also appear nested
/// inside [Track] objects.
class Artist {
  const Artist({
    required this.id,
    required this.name,
    this.pictureId,
    this.popularity,
    this.roles,
  });

  /// Unique artist identifier.
  final int id;

  /// Display name of the artist.
  final String name;

  /// Tidal image identifier for the artist picture.
  final String? pictureId;

  /// Popularity score (0-100), if available from the API.
  final int? popularity;

  /// Artist roles (e.g. 'ARTIST', 'PRODUCER', 'COMPOSER').
  final List<String>? roles;

  // ---------------------------------------------------------------------------
  // JSON serialisation
  // ---------------------------------------------------------------------------

  /// Parses an [Artist] from a JSON map.
  factory Artist.fromJson(Map<String, dynamic> json) {
    return Artist(
      id: json['id'] as int,
      name: json['name'] as String,
      pictureId: json['picture'] as String?,
      popularity: json['popularity'] as int?,
      roles: (json['roles'] as List<dynamic>?)
          ?.map((r) => r.toString())
          .toList(),
    );
  }

  /// Serialises this artist to a JSON-compatible map.
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      if (pictureId != null) 'picture': pictureId,
      if (popularity != null) 'popularity': popularity,
      if (roles != null) 'roles': roles,
    };
  }

  // ---------------------------------------------------------------------------
  // Equality & debugging
  // ---------------------------------------------------------------------------

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Artist && runtimeType == other.runtimeType && id == other.id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'Artist(id: $id, name: $name)';
}
