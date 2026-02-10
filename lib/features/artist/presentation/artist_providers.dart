import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:bitperfect/features/artist/data/artist_datasource.dart';
import 'package:bitperfect/features/artist/data/artist_repository_impl.dart';
import 'package:bitperfect/features/artist/domain/artist_detail.dart';
import 'package:bitperfect/features/artist/domain/artist_repository.dart';
import 'package:bitperfect/features/search/domain/track.dart';
import 'package:bitperfect/features/search/presentation/search_providers.dart';

/// Data source for artist API calls.
final artistDatasourceProvider = Provider<ArtistRemoteDatasource>((ref) {
  return ArtistRemoteDatasource(ref.watch(failoverClientProvider));
});

/// Cached artist repository.
final artistRepositoryProvider = Provider<ArtistRepository>((ref) {
  return ArtistRepositoryImpl(ref.watch(artistDatasourceProvider));
});

/// Fetches artist detail by ID.
final artistDetailProvider = FutureProvider.autoDispose
    .family<ArtistDetail, int>((ref, artistId) {
      return ref.watch(artistRepositoryProvider).getArtist(artistId);
    });

/// Fetches artist mix tracks by mix ID.
final artistMixProvider = FutureProvider.autoDispose
    .family<List<Track>, String>((ref, mixId) {
      return ref.watch(artistRepositoryProvider).getArtistMix(mixId);
    });
