import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:bitperfect/features/library/data/favorites_repository_impl.dart';
import 'package:bitperfect/features/library/domain/favorites_repository.dart';
import 'package:bitperfect/features/search/domain/track.dart';

/// Singleton favorites repository instance.
final favoritesRepositoryProvider = Provider<FavoritesRepository>((ref) {
  return FavoritesRepositoryImpl();
});

/// Manages the set of favorite track IDs and the full list of favorited tracks.
class FavoritesNotifier extends StateNotifier<FavoritesState> {
  FavoritesNotifier(this._repository) : super(const FavoritesState()) {
    _loadFavorites();
  }

  final FavoritesRepository _repository;

  Future<void> _loadFavorites() async {
    try {
      await _repository.init();
      final tracks = await _repository.getAll();
      final ids = tracks.map((t) => t.id).toSet();
      state = FavoritesState(tracks: tracks, favoriteIds: ids);
    } catch (e) {
      debugPrint('[BitPerfect] Failed to load favorites: $e');
      state = const FavoritesState(); // Gracefully degrade to empty state
    }
  }

  bool isFavorite(int trackId) => state.favoriteIds.contains(trackId);

  /// Refreshes the favorites list from the repository.
  Future<void> refresh() async {
    await _loadFavorites();
  }

  /// Toggles the favorite status of a track.
  ///
  /// Returns `true` if the operation succeeded, `false` if it failed.
  /// The state is updated optimistically and rolled back on error.
  Future<bool> toggle(Track track) async {
    final wasFavorite = isFavorite(track.id);
    final previousState = state;

    // Optimistically update state
    if (wasFavorite) {
      state = FavoritesState(
        tracks: state.tracks.where((t) => t.id != track.id).toList(),
        favoriteIds: {...state.favoriteIds}..remove(track.id),
      );
    } else {
      state = FavoritesState(
        tracks: [...state.tracks, track],
        favoriteIds: {...state.favoriteIds, track.id},
      );
    }

    try {
      if (wasFavorite) {
        await _repository.remove(track.id);
      } else {
        await _repository.add(track);
      }
      return true;
    } catch (e) {
      // Rollback state on error
      debugPrint('[BitPerfect] Failed to toggle favorite: $e');
      state = previousState;
      return false;
    }
  }
}

/// Immutable snapshot of the favorites state.
class FavoritesState {
  const FavoritesState({this.tracks = const [], this.favoriteIds = const {}});

  final List<Track> tracks;
  final Set<int> favoriteIds;
}

/// The main favorites state provider.
final favoritesProvider =
    StateNotifierProvider<FavoritesNotifier, FavoritesState>((ref) {
      return FavoritesNotifier(ref.watch(favoritesRepositoryProvider));
    });
