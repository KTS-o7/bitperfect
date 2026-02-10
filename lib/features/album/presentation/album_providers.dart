import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:bitperfect/core/cache/persistent_cache.dart';
import 'package:bitperfect/features/search/presentation/search_providers.dart';

import '../data/album_datasource.dart';
import '../data/album_repository_impl.dart';
import '../domain/album_detail.dart';
import '../domain/album_repository.dart';

// ---------------------------------------------------------------------------
// Infrastructure providers
// ---------------------------------------------------------------------------

/// Remote data source for album detail API calls.
///
/// Reuses the shared [failoverClientProvider] from the search feature.
final albumDatasourceProvider = Provider<AlbumRemoteDatasource>((ref) {
  return AlbumRemoteDatasource(client: ref.watch(failoverClientProvider));
});

/// Album repository with persistent Hive-backed caching (24-hour TTL).
final albumRepositoryProvider = Provider<AlbumRepository>((ref) {
  return AlbumRepositoryImpl(
    datasource: ref.watch(albumDatasourceProvider),
    cache: PersistentCache(
      boxName: 'album_cache',
      ttl: const Duration(hours: 24),
    ),
  );
});

// ---------------------------------------------------------------------------
// Data provider
// ---------------------------------------------------------------------------

/// Fetches the full detail of an album by its [albumId].
///
/// Returns an [AsyncValue<AlbumDetail>] that UI widgets can pattern-match on
/// to render loading / error / data states.
///
/// Usage:
/// ```dart
/// final albumAsync = ref.watch(albumDetailProvider(12345));
/// albumAsync.when(
///   data: (detail) => ...,
///   loading: () => ...,
///   error: (e, st) => ...,
/// );
/// ```
final albumDetailProvider = FutureProvider.autoDispose.family<AlbumDetail, int>(
  (ref, albumId) async {
    final repository = ref.watch(albumRepositoryProvider);
    return repository.getAlbumDetail(albumId);
  },
);
