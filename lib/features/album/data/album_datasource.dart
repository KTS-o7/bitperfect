import 'package:bitperfect/core/constants/api_constants.dart';
import 'package:bitperfect/core/network/failover_client.dart';

import '../domain/album_detail.dart';

/// Remote data source for album detail API calls.
///
/// Handles the raw HTTP request via [FailoverClient] and parses the JSON
/// response into an [AlbumDetail] domain model.
class AlbumRemoteDatasource {
  const AlbumRemoteDatasource({required FailoverClient client})
      : _client = client;

  final FailoverClient _client;

  /// Fetches the full album detail (metadata + tracklist) for [albumId].
  ///
  /// API: `GET /album/?id={albumId}`
  ///
  /// Response shape:
  /// ```json
  /// {
  ///   "id": 12345,
  ///   "title": "Album Title",
  ///   "cover": "uuid-cover-id",
  ///   "artist": { "id": 678, "name": "Artist Name" },
  ///   "numberOfTracks": 12,
  ///   "duration": 3600,
  ///   "releaseDate": "2024-01-15",
  ///   "items": [
  ///     { "item": { ...track fields... }, "type": "track" }
  ///   ]
  /// }
  /// ```
  Future<AlbumDetail> getAlbumDetail(int albumId) async {
    final response = await _client.get<Map<String, dynamic>>(
      ApiConstants.albumDetailPath,
      queryParameters: ApiConstants.albumDetailParams(albumId.toString()),
    );

    final json = response.data!;
    return AlbumDetail.fromJson(json);
  }
}
