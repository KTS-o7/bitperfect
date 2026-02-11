import 'package:flutter/foundation.dart';

import 'package:bitperfect/core/network/failover_client.dart';
import 'package:bitperfect/features/search/domain/track.dart';

/// Remote data source for fetching track recommendations.
class RecommendationsDatasource {
  RecommendationsDatasource(this._client);

  final FailoverClient _client;

  /// Fetches up to 20 similar tracks for the given [trackId].
  Future<List<Track>> fetchRecommendations(int trackId) async {
    final response = await _client.get<Map<String, dynamic>>(
      '/recommendations/',
      queryParameters: {'id': trackId},
    );

    final data = response.data;
    if (data == null) {
      throw const FormatException(
        'Server returned null response for recommendations',
      );
    }
    final tracks = <Track>[];

    // Try common response shapes.
    final items =
        data['items'] as List<dynamic>? ??
        (data['data'] is Map
            ? (data['data'] as Map)['items'] as List<dynamic>?
            : null) ??
        (data['data'] is List ? data['data'] as List<dynamic> : null);

    if (items != null) {
      for (final item in items) {
        try {
          tracks.add(Track.fromJson(item as Map<String, dynamic>));
        } catch (e) {
          // Skip unparseable items but log for debugging.
          debugPrint('[BitPerfect] Failed to parse recommendation track: $e');
        }
      }
    }

    return tracks;
  }
}
