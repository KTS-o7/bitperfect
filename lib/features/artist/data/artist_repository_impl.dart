import 'package:flutter/foundation.dart';

import 'package:bitperfect/core/cache/memory_cache.dart';
import 'package:bitperfect/features/artist/data/artist_datasource.dart';
import 'package:bitperfect/features/artist/domain/artist_detail.dart';
import 'package:bitperfect/features/artist/domain/artist_repository.dart';
import 'package:bitperfect/features/search/domain/track.dart';

/// Cached implementation of [ArtistRepository].
class ArtistRepositoryImpl implements ArtistRepository {
  ArtistRepositoryImpl(this._datasource);

  final ArtistRemoteDatasource _datasource;

  final _artistCache = MemoryCache<ArtistDetail>(maxSize: 50);
  final _mixCache = MemoryCache<List<Track>>(maxSize: 20);

  @override
  Future<ArtistDetail> getArtist(int artistId) async {
    final key = 'artist_$artistId';
    final cached = _artistCache.get(key);
    if (cached != null) return cached;

    final json = await _datasource.fetchArtist(artistId);
    final detail = ArtistDetail.fromJson(json);
    _artistCache.put(key, detail);
    return detail;
  }

  @override
  Future<List<Track>> getArtistMix(String mixId) async {
    final key = 'mix_$mixId';
    final cached = _mixCache.get(key);
    if (cached != null) return cached;

    final json = await _datasource.fetchMix(mixId);

    // Parse tracks from the mix response.
    final List<Track> tracks = [];
    final items = json['items'] as List<dynamic>?;
    if (items != null) {
      for (final item in items) {
        try {
          tracks.add(Track.fromJson(item as Map<String, dynamic>));
        } catch (e) {
          // Skip unparseable items but log for debugging.
          debugPrint('[BitPerfect] Failed to parse artist mix track: $e');
        }
      }
    }

    _mixCache.put(key, tracks);
    return tracks;
  }
}
