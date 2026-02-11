import 'package:bitperfect/core/network/failover_client.dart';

/// Remote data source for artist-related API calls.
class ArtistRemoteDatasource {
  ArtistRemoteDatasource(this._client);

  final FailoverClient _client;

  /// Fetches artist details from GET /artist/?id={artistId}.
  Future<Map<String, dynamic>> fetchArtist(int artistId) async {
    final response = await _client.get<Map<String, dynamic>>(
      '/artist/',
      queryParameters: {'id': artistId},
    );
    final data = response.data;
    if (data == null) {
      throw const FormatException(
        'Server returned null response for artist details',
      );
    }
    return data;
  }

  /// Fetches an artist mix from GET /mix/?id={mixId}.
  Future<Map<String, dynamic>> fetchMix(String mixId) async {
    final response = await _client.get<Map<String, dynamic>>(
      '/mix/',
      queryParameters: {'id': mixId},
    );
    final data = response.data;
    if (data == null) {
      throw const FormatException(
        'Server returned null response for top tracks',
      );
    }
    return data;
  }
}
