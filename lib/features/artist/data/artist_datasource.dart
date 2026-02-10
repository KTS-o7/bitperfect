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
    return response.data!;
  }

  /// Fetches an artist mix from GET /mix/?id={mixId}.
  Future<Map<String, dynamic>> fetchMix(String mixId) async {
    final response = await _client.get<Map<String, dynamic>>(
      '/mix/',
      queryParameters: {'id': mixId},
    );
    return response.data!;
  }
}
