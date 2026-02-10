import 'package:bitperfect/features/player/data/stream_datasource.dart';
import 'package:bitperfect/features/player/domain/stream_manifest.dart';

/// Repository that manages stream URL resolution with an LRU-bounded in-memory cache.
///
/// Resolved [StreamManifest] objects are cached using a composite key of
/// `trackId:quality`. Before returning a cached entry, the repository checks
/// whether the manifest has expired (5-minute TTL). Expired entries are
/// transparently re-fetched.
///
/// The cache is bounded by [maxCacheSize] entries. When the limit is reached,
/// the least recently used (oldest accessed) entries are evicted first.
class StreamRepositoryImpl {
  StreamRepositoryImpl(this._datasource, {this.maxCacheSize = 100});

  final StreamRemoteDatasource _datasource;

  /// Maximum number of cached manifests before LRU eviction.
  /// Default is 100 entries (~100 tracks at one quality tier).
  final int maxCacheSize;

  /// In-memory cache of resolved manifests, keyed by `"trackId:quality"`.
  /// Uses a [LinkedHashMap] to maintain insertion/access order for LRU eviction.
  /// Dart's default Map implementation is already a LinkedHashMap.
  final Map<String, StreamManifest> _cache = {};

  // ---------------------------------------------------------------------------
  // Public API
  // ---------------------------------------------------------------------------

  /// Resolves the stream URL for the given [trackId] and [quality].
  ///
  /// Returns a cached manifest if available and not expired. Otherwise
  /// fetches a fresh manifest from the remote data source.
  Future<StreamManifest> resolveStreamUrl(int trackId, String quality) async {
    final cacheKey = _cacheKey(trackId, quality);

    final cached = _cache[cacheKey];
    if (cached != null && !cached.isExpired) {
      // Move to end of map (most recently used) for LRU tracking
      _cache.remove(cacheKey);
      _cache[cacheKey] = cached;
      return cached;
    }

    // Cache miss or expired — fetch fresh.
    final manifest = await _datasource.resolveStreamUrl(trackId, quality);
    _cacheWithEviction(cacheKey, manifest);
    return manifest;
  }

  /// Forces a fresh resolution, bypassing the cache entirely.
  ///
  /// This is used for 403 recovery: when a stream URL has been rejected by
  /// the CDN, we discard the cached manifest and fetch a new one.
  Future<StreamManifest> reResolve(int trackId, String quality) async {
    final cacheKey = _cacheKey(trackId, quality);

    // Remove the stale entry first.
    _cache.remove(cacheKey);

    final manifest = await _datasource.resolveStreamUrl(trackId, quality);
    _cacheWithEviction(cacheKey, manifest);
    return manifest;
  }

  /// Returns the current number of cached entries.
  int get cacheSize => _cache.length;

  /// Removes all cached manifests.
  void clearCache() {
    _cache.clear();
  }

  /// Removes the cached manifest for a specific track and quality.
  void invalidate(int trackId, String quality) {
    _cache.remove(_cacheKey(trackId, quality));
  }

  /// Removes all expired entries from the cache.
  ///
  /// This can be called periodically to free memory from stale entries.
  void pruneExpired() {
    _cache.removeWhere((_, manifest) => manifest.isExpired);
  }

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------

  /// Builds the composite cache key for a track + quality combination.
  String _cacheKey(int trackId, String quality) => '$trackId:$quality';

  /// Adds a manifest to the cache, evicting LRU entries if over capacity.
  void _cacheWithEviction(String key, StreamManifest manifest) {
    // If key already exists, remove it first so re-adding puts it at the end
    _cache.remove(key);

    // Evict oldest entries (first in map) if at capacity
    while (_cache.length >= maxCacheSize) {
      final oldestKey = _cache.keys.first;
      _cache.remove(oldestKey);
    }

    _cache[key] = manifest;
  }
}
