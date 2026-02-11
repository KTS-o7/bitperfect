import 'package:flutter/foundation.dart';

import 'package:bitperfect/core/cache/persistent_cache.dart';

import '../domain/album_detail.dart';
import '../domain/album_repository.dart';
import 'album_datasource.dart';

/// Concrete [AlbumRepository] backed by the remote API with a persistent
/// Hive-backed cache layer.
///
/// Cache entries use the key `album:{albumId}` and a 24-hour TTL. On a cache
/// miss (or expiration), the remote datasource is queried and the result is
/// stored.
class AlbumRepositoryImpl implements AlbumRepository {
  AlbumRepositoryImpl({
    required AlbumRemoteDatasource datasource,
    required PersistentCache cache,
  }) : _datasource = datasource,
       _cache = cache;

  final AlbumRemoteDatasource _datasource;
  final PersistentCache _cache;

  /// Whether the persistent cache has been initialised for this repository.
  bool _cacheInitialised = false;

  // ---------------------------------------------------------------------------
  // AlbumRepository implementation
  // ---------------------------------------------------------------------------

  @override
  Future<AlbumDetail> getAlbumDetail(int albumId) async {
    await _ensureCacheInitialised();

    final cacheKey = 'album:$albumId';

    // Try cache first.
    final cached = await _cache.get(cacheKey);
    if (cached != null && cached is Map<String, dynamic>) {
      try {
        return AlbumDetail.fromJson(cached);
      } catch (e) {
        // Corrupt cache entry — fall through to network.
        debugPrint('[BitPerfect] Corrupt album cache entry $cacheKey: $e');
        await _cache.remove(cacheKey);
      }
    }

    // Cache miss — fetch from the network.
    final detail = await _datasource.getAlbumDetail(albumId);

    // Store in cache.
    await _cache.put(cacheKey, detail.toJson());

    return detail;
  }

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------

  Future<void> _ensureCacheInitialised() async {
    if (!_cacheInitialised) {
      await _cache.init();
      _cacheInitialised = true;
    }
  }
}
