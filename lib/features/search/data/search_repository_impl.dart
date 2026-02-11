import 'package:dio/dio.dart';

import 'package:bitperfect/core/cache/memory_cache.dart';

import '../domain/search_repository.dart';
import '../domain/search_result.dart';
import 'search_datasource.dart';

/// A timestamped wrapper around [SearchResult] so the repository can decide
/// whether a cached entry is still fresh.
class _CachedEntry {
  _CachedEntry(this.result) : storedAt = DateTime.now();

  final SearchResult result;
  final DateTime storedAt;

  /// Whether this entry is older than [maxAge].
  bool isExpired({Duration maxAge = const Duration(minutes: 5)}) {
    return DateTime.now().difference(storedAt) > maxAge;
  }
}

/// Concrete [SearchRepository] backed by the remote API with an in-memory
/// LRU cache layer.
///
/// Cached results are considered valid for [_cacheDuration] (5 minutes). After
/// that period, a fresh network request is made and the cache is updated.
class SearchRepositoryImpl implements SearchRepository {
  SearchRepositoryImpl({
    required SearchRemoteDatasource datasource,
    int cacheMaxSize = 100,
  }) : _datasource = datasource,
       _cache = MemoryCache<_CachedEntry>(maxSize: cacheMaxSize);

  final SearchRemoteDatasource _datasource;
  final MemoryCache<_CachedEntry> _cache;

  /// How long a cached search result is considered valid.
  static const Duration _cacheDuration = Duration(minutes: 5);

  // ---------------------------------------------------------------------------
  // SearchRepository implementation
  // ---------------------------------------------------------------------------

  @override
  Future<SearchResult> searchTracks(
    String query, {
    int offset = 0,
    int limit = 20,
    CancelToken? cancelToken,
  }) {
    final key = _buildCacheKey('tracks', query, offset, limit);
    return _cachedOrFetch(
      key,
      () => _datasource.searchTracks(
        query,
        offset: offset,
        limit: limit,
        cancelToken: cancelToken,
      ),
    );
  }

  @override
  Future<SearchResult> searchAlbums(
    String query, {
    int offset = 0,
    int limit = 20,
    CancelToken? cancelToken,
  }) {
    final key = _buildCacheKey('albums', query, offset, limit);
    return _cachedOrFetch(
      key,
      () => _datasource.searchAlbums(
        query,
        offset: offset,
        limit: limit,
        cancelToken: cancelToken,
      ),
    );
  }

  @override
  Future<SearchResult> searchArtists(
    String query, {
    int offset = 0,
    int limit = 20,
    CancelToken? cancelToken,
  }) {
    final key = _buildCacheKey('artists', query, offset, limit);
    return _cachedOrFetch(
      key,
      () => _datasource.searchArtists(
        query,
        offset: offset,
        limit: limit,
        cancelToken: cancelToken,
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------

  /// Builds a deterministic cache key from the search parameters.
  String _buildCacheKey(String type, String query, int offset, int limit) {
    // Normalise the query to lower-case so "Daft Punk" and "daft punk" share
    // the same cache slot.
    return '$type:${query.toLowerCase().trim()}:$offset:$limit';
  }

  /// Returns a cached [SearchResult] if one exists and is still fresh;
  /// otherwise calls [fetch], stores the result, and returns it.
  Future<SearchResult> _cachedOrFetch(
    String key,
    Future<SearchResult> Function() fetch,
  ) async {
    final cached = _cache.get(key);
    if (cached != null && !cached.isExpired(maxAge: _cacheDuration)) {
      return cached.result;
    }

    final result = await fetch();
    _cache.put(key, _CachedEntry(result));
    return result;
  }
}
