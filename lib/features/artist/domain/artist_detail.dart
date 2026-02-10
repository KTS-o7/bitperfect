import 'package:bitperfect/features/search/domain/artist.dart';

/// Extended artist model with additional fields from the /artist/ endpoint.
class ArtistDetail {
  const ArtistDetail({
    required this.artist,
    this.artistTypes,
    this.mixes,
  });

  /// The base artist info.
  final Artist artist;

  /// Artist types (e.g. ['ARTIST', 'CONTRIBUTOR']).
  final List<String>? artistTypes;

  /// Map of mix type to mix ID (e.g. {'ARTIST_MIX': 'abc123'}).
  final Map<String, String>? mixes;

  /// The ARTIST_MIX ID, if available.
  String? get artistMixId => mixes?['ARTIST_MIX'];

  factory ArtistDetail.fromJson(Map<String, dynamic> json) {
    // Parse mixes — the API returns a map of mix type -> mix ID.
    Map<String, String>? mixes;
    final rawMixes = json['mixes'] as Map<String, dynamic>?;
    if (rawMixes != null) {
      mixes = rawMixes.map((key, value) => MapEntry(key, value.toString()));
    }

    return ArtistDetail(
      artist: Artist(
        id: json['id'] as int,
        name: json['name'] as String,
        pictureId: json['picture'] as String?,
        popularity: json['popularity'] as int?,
        roles: (json['artistRoles'] as List<dynamic>?)
                ?.map((r) {
                  if (r is Map<String, dynamic>) {
                    return r['categoryId']?.toString() ?? r.toString();
                  }
                  return r.toString();
                })
                .toList() ??
            (json['roles'] as List<dynamic>?)
                ?.map((r) => r.toString())
                .toList(),
      ),
      artistTypes: (json['artistTypes'] as List<dynamic>?)
          ?.map((t) => t.toString())
          .toList(),
      mixes: mixes,
    );
  }
}
