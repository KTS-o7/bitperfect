import 'package:dio/dio.dart';

import 'search_result.dart';

/// Contract for fetching search results.
///
/// Implementations may fetch from the network, return cached data, or combine
/// both strategies.
abstract class SearchRepository {
  /// Search for tracks matching [query].
  ///
  /// Returns a paginated [SearchResult] whose [SearchResult.tracks] list is
  /// populated. Use [offset] and [limit] for pagination.
  ///
  /// Pass a [cancelToken] to allow cancelling the request.
  Future<SearchResult> searchTracks(
    String query, {
    int offset = 0,
    int limit = 20,
    CancelToken? cancelToken,
  });

  /// Search for albums matching [query].
  ///
  /// Returns a paginated [SearchResult] whose [SearchResult.albums] list is
  /// populated.
  ///
  /// Pass a [cancelToken] to allow cancelling the request.
  Future<SearchResult> searchAlbums(
    String query, {
    int offset = 0,
    int limit = 20,
    CancelToken? cancelToken,
  });

  /// Search for artists matching [query].
  ///
  /// Returns a paginated [SearchResult] whose [SearchResult.artists] list is
  /// populated.
  ///
  /// Pass a [cancelToken] to allow cancelling the request.
  Future<SearchResult> searchArtists(
    String query, {
    int offset = 0,
    int limit = 20,
    CancelToken? cancelToken,
  });
}
