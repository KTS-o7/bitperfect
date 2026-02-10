import 'package:flutter/foundation.dart';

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
  /// Response shape (wrapped in data envelope):
  /// ```json
  /// {
  ///   "version": "2.4",
  ///   "data": {
  ///     "id": 12345,
  ///     "title": "Album Title",
  ///     "cover": "uuid-cover-id",
  ///     "artist": { "id": 678, "name": "Artist Name" },
  ///     "numberOfTracks": 12,
  ///     "duration": 3600,
  ///     "releaseDate": "2024-01-15",
  ///     "items": [
  ///       { "item": { ...track fields... }, "type": "track" }
  ///     ]
  ///   }
  /// }
  /// ```
  Future<AlbumDetail> getAlbumDetail(int albumId) async {
    debugPrint('[BitPerfect] Fetching album detail for ID: $albumId');

    try {
      final response = await _client.get<Map<String, dynamic>>(
        ApiConstants.albumDetailPath,
        queryParameters: ApiConstants.albumDetailParams(albumId.toString()),
      );

      final json = response.data;

      if (json == null) {
        debugPrint('[BitPerfect] Album API returned null data');
        throw Exception('Album not found');
      }

      // The API wraps the album data in a "data" envelope
      final albumData = json['data'] as Map<String, dynamic>? ?? json;

      debugPrint('[BitPerfect] Album title: ${albumData['title']}');
      debugPrint(
        '[BitPerfect] Album items count: ${(albumData['items'] as List?)?.length ?? 0}',
      );

      return AlbumDetail.fromJson(albumData);
    } catch (e, stack) {
      debugPrint('[BitPerfect] Album fetch error: $e');
      debugPrint('[BitPerfect] Stack: $stack');
      rethrow;
    }
  }
}
