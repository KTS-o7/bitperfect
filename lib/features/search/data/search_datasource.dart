import 'package:dio/dio.dart';

import 'package:bitperfect/core/constants/api_constants.dart';
import 'package:bitperfect/core/network/failover_client.dart';

import '../domain/album.dart';
import '../domain/artist.dart';
import '../domain/search_result.dart';
import '../domain/track.dart';

/// Remote data source for all search-related API calls.
///
/// Handles the raw HTTP requests via [FailoverClient] and parses the JSON
/// response envelopes into domain models.
class SearchRemoteDatasource {
  const SearchRemoteDatasource({required FailoverClient client})
    : _client = client;

  final FailoverClient _client;

  // ---------------------------------------------------------------------------
  // Track search
  // ---------------------------------------------------------------------------

  /// Searches for tracks matching [query].
  ///
  /// API: `GET /search/?s={query}&offset={offset}&limit={limit}`
  ///
  /// Response shape:
  /// ```json
  /// { "data": { "limit": 25, "offset": 0, "totalNumberOfItems": 300,
  ///             "items": [ ...track objects... ] } }
  /// ```
  ///
  /// Pass a [cancelToken] to allow cancelling the request (e.g., when the user
  /// types a new query before the previous one completes).
  Future<SearchResult> searchTracks(
    String query, {
    int offset = 0,
    int limit = 20,
    CancelToken? cancelToken,
  }) async {
    final response = await _client.get<Map<String, dynamic>>(
      ApiConstants.searchTracksPath,
      queryParameters: ApiConstants.searchTracksParams(
        query,
        offset: offset,
        limit: limit,
      ),
      cancelToken: cancelToken,
    );

    final json = response.data;
    if (json == null) {
      throw const FormatException(
        'Server returned null response for track search',
      );
    }
    final data = json['data'] as Map<String, dynamic>;

    final items = data['items'] as List<dynamic>? ?? [];
    final tracks = items
        .map((item) => Track.fromJson(item as Map<String, dynamic>))
        .toList();

    return SearchResult(
      tracks: tracks,
      totalTracks: (data['totalNumberOfItems'] as int?) ?? 0,
      offset: (data['offset'] as int?) ?? offset,
      limit: (data['limit'] as int?) ?? limit,
    );
  }

  // ---------------------------------------------------------------------------
  // Album search
  // ---------------------------------------------------------------------------

  /// Searches for albums matching [query].
  ///
  /// API: `GET /search/?al={query}&offset={offset}&limit={limit}`
  ///
  /// Response shape:
  /// ```json
  /// { "data": { "albums": { "limit": 25, "offset": 0,
  ///     "totalNumberOfItems": 100, "items": [ ...album objects... ] } } }
  /// ```
  ///
  /// Pass a [cancelToken] to allow cancelling the request.
  Future<SearchResult> searchAlbums(
    String query, {
    int offset = 0,
    int limit = 20,
    CancelToken? cancelToken,
  }) async {
    final response = await _client.get<Map<String, dynamic>>(
      ApiConstants.searchAlbumsPath,
      queryParameters: ApiConstants.searchAlbumsParams(
        query,
        offset: offset,
        limit: limit,
      ),
      cancelToken: cancelToken,
    );

    final json = response.data;
    if (json == null) {
      throw const FormatException(
        'Server returned null response for album search',
      );
    }
    final data = json['data'] as Map<String, dynamic>;
    final albumsWrapper = data['albums'] as Map<String, dynamic>;

    final items = albumsWrapper['items'] as List<dynamic>? ?? [];
    final albums = items
        .map((item) => Album.fromJson(item as Map<String, dynamic>))
        .toList();

    return SearchResult(
      albums: albums,
      totalAlbums: (albumsWrapper['totalNumberOfItems'] as int?) ?? 0,
      offset: (albumsWrapper['offset'] as int?) ?? offset,
      limit: (albumsWrapper['limit'] as int?) ?? limit,
    );
  }

  // ---------------------------------------------------------------------------
  // Artist search
  // ---------------------------------------------------------------------------

  /// Searches for artists matching [query].
  ///
  /// API: `GET /search/?a={query}&offset={offset}&limit={limit}`
  ///
  /// Response shape:
  /// ```json
  /// { "data": { "artists": { "limit": 25, "offset": 0,
  ///     "totalNumberOfItems": 50, "items": [ ...artist objects... ] } } }
  /// ```
  ///
  /// Pass a [cancelToken] to allow cancelling the request.
  Future<SearchResult> searchArtists(
    String query, {
    int offset = 0,
    int limit = 20,
    CancelToken? cancelToken,
  }) async {
    final response = await _client.get<Map<String, dynamic>>(
      ApiConstants.searchArtistsPath,
      queryParameters: ApiConstants.searchArtistsParams(
        query,
        offset: offset,
        limit: limit,
      ),
      cancelToken: cancelToken,
    );

    final json = response.data;
    if (json == null) {
      throw const FormatException(
        'Server returned null response for artist search',
      );
    }
    final data = json['data'] as Map<String, dynamic>;
    final artistsWrapper = data['artists'] as Map<String, dynamic>;

    final items = artistsWrapper['items'] as List<dynamic>? ?? [];
    final artists = items
        .map((item) => Artist.fromJson(item as Map<String, dynamic>))
        .toList();

    return SearchResult(
      artists: artists,
      totalArtists: (artistsWrapper['totalNumberOfItems'] as int?) ?? 0,
      offset: (artistsWrapper['offset'] as int?) ?? offset,
      limit: (artistsWrapper['limit'] as int?) ?? limit,
    );
  }
}
