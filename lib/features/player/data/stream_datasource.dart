import 'package:flutter/foundation.dart';

import 'package:bitperfect/core/constants/api_constants.dart';
import 'package:bitperfect/core/network/failover_client.dart';
import 'package:bitperfect/features/player/domain/stream_manifest.dart';

/// Remote data source responsible for resolving stream URLs from the
/// `/track/` API endpoint.
///
/// This class handles the raw HTTP call and parses the response into a
/// [StreamManifest]. It supports both manifest formats returned by the API:
///   - JSON object with a `urls` array (typical for AAC/HIGH quality)
///   - Base64-encoded JSON string (typical for FLAC/lossless quality)
class StreamRemoteDatasource {
  StreamRemoteDatasource(this._client);

  final FailoverClient _client;

  /// Resolves the stream URL for the given [trackId] at the specified
  /// [quality] tier.
  ///
  /// The [quality] parameter should be the API value from [QualityTier]
  /// (e.g. "HIGH", "LOSSLESS", "HI_RES_LOSSLESS").
  ///
  /// Returns a fully-populated [StreamManifest] with the stream URL and
  /// audio metadata.
  ///
  /// Throws on network errors, server errors, or if the response cannot
  /// be parsed.
  Future<StreamManifest> resolveStreamUrl(int trackId, String quality) async {
    final response = await _client.get<Map<String, dynamic>>(
      ApiConstants.trackStreamPath,
      queryParameters: ApiConstants.trackStreamParams(
        trackId.toString(),
        quality,
      ),
    );

    final responseData = response.data;
    if (responseData == null) {
      throw const FormatException(
        'Track stream API returned a null response body.',
      );
    }

    // The API wraps the stream data under a `data` key.
    final data = responseData['data'] as Map<String, dynamic>?;
    if (data == null) {
      throw const FormatException(
        'Track stream API response missing "data" field.',
      );
    }

    // Determine which server instance fulfilled this request.
    // We extract the origin from the request URL in the response.
    final requestUrl = response.requestOptions.uri.toString();
    final serverUrl = _extractServerUrl(requestUrl);

    return StreamManifest.fromApiResponse(data, quality, serverUrl);
  }

  /// Extracts the server base URL (scheme + host) from a full request URL.
  String _extractServerUrl(String fullUrl) {
    try {
      final uri = Uri.parse(fullUrl);
      return '${uri.scheme}://${uri.host}';
    } catch (e) {
      debugPrint('[BitPerfect] Failed to extract server URL from $fullUrl: $e');
      return '';
    }
  }
}
