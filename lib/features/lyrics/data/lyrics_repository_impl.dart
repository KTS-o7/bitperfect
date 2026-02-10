import 'package:bitperfect/core/cache/memory_cache.dart';
import 'package:bitperfect/features/lyrics/data/lyrics_datasource.dart';
import 'package:bitperfect/features/lyrics/domain/lyrics_repository.dart';
import 'package:bitperfect/features/lyrics/domain/synced_lyrics.dart';

/// A cache entry that wraps [SyncedLyrics] with a timestamp for TTL checks.
class LyricsCacheEntry {
  LyricsCacheEntry({required this.lyrics, required this.cachedAt});

  /// The cached lyrics (may be `null` if the API returned no results, so we
  /// cache the "miss" too to avoid re-fetching).
  final SyncedLyrics? lyrics;

  /// When this entry was written to the cache.
  final DateTime cachedAt;
}

/// Implementation of [LyricsRepository] that combines a remote data source
/// with an in-memory cache.
///
/// Cache entries are valid for 24 hours. After that, a fresh fetch is made.
class LyricsRepositoryImpl implements LyricsRepository {
  LyricsRepositoryImpl({
    required LyricsRemoteDatasource datasource,
    MemoryCache<LyricsCacheEntry>? cache,
  }) : _datasource = datasource,
       _cache = cache ?? MemoryCache<LyricsCacheEntry>(maxSize: 50);

  final LyricsRemoteDatasource _datasource;
  final MemoryCache<LyricsCacheEntry> _cache;

  /// Cache TTL: 24 hours.
  static const Duration _cacheTtl = Duration(hours: 24);

  @override
  Future<SyncedLyrics?> getLyrics(
    int trackId,
    String trackTitle,
    String artistName,
  ) async {
    final cacheKey = 'lyrics:$trackId';

    // Check cache first.
    final cached = _cache.get(cacheKey);
    if (cached != null) {
      final age = DateTime.now().difference(cached.cachedAt);
      if (age < _cacheTtl) {
        return cached.lyrics;
      }
      // Expired — remove and re-fetch.
      _cache.remove(cacheKey);
    }

    // Fetch from remote.
    final lyrics = await _datasource.fetchLyrics(
      trackId,
      trackTitle,
      artistName,
    );

    // Cache the result (including nulls to avoid re-fetching misses).
    _cache.put(
      cacheKey,
      LyricsCacheEntry(lyrics: lyrics, cachedAt: DateTime.now()),
    );

    return lyrics;
  }
}
