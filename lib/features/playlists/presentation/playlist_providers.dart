import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:bitperfect/features/playlists/data/playlist.dart';
import 'package:bitperfect/features/playlists/data/playlist_repository.dart';
import 'package:bitperfect/features/search/domain/track.dart';

/// Provides the playlist repository instance.
final playlistRepositoryProvider = Provider<PlaylistRepository>((ref) {
  return PlaylistRepository();
});

/// Provides all playlists, sorted by most recently updated.
final playlistsProvider = FutureProvider<List<Playlist>>((ref) async {
  final repo = ref.watch(playlistRepositoryProvider);
  return repo.getAll();
});

/// Provides a single playlist by ID.
final playlistByIdProvider = FutureProvider.family<Playlist?, String>((
  ref,
  id,
) async {
  final repo = ref.watch(playlistRepositoryProvider);
  return repo.getById(id);
});

/// Notifier for managing playlist operations with UI state.
class PlaylistNotifier extends StateNotifier<AsyncValue<List<Playlist>>> {
  PlaylistNotifier(this._repository) : super(const AsyncValue.loading()) {
    _load();
  }

  final PlaylistRepository _repository;

  Future<void> _load() async {
    state = const AsyncValue.loading();
    try {
      final playlists = await _repository.getAll();
      state = AsyncValue.data(playlists);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> refresh() async {
    await _load();
  }

  Future<Playlist> create(String name, {String? description}) async {
    final playlist = await _repository.create(name, description: description);
    await _load();
    return playlist;
  }

  Future<void> delete(String id) async {
    await _repository.delete(id);
    await _load();
  }

  Future<void> rename(String id, String newName) async {
    await _repository.rename(id, newName);
    await _load();
  }

  /// Adds a track to a playlist. Returns true on success, false on failure.
  Future<bool> addTrack(String playlistId, Track track) async {
    try {
      await _repository.addTrackToPlaylist(playlistId, track);
      await _load();
      return true;
    } catch (e) {
      debugPrint('[BitPerfect] Failed to add track to playlist: $e');
      return false;
    }
  }

  /// Removes a track from a playlist. Returns true on success, false on failure.
  Future<bool> removeTrack(String playlistId, int trackId) async {
    try {
      await _repository.removeTrackFromPlaylist(playlistId, trackId);
      await _load();
      return true;
    } catch (e) {
      debugPrint('[BitPerfect] Failed to remove track from playlist: $e');
      return false;
    }
  }

  Future<void> reorderTracks(
    String playlistId,
    int oldIndex,
    int newIndex,
  ) async {
    await _repository.reorderTracks(playlistId, oldIndex, newIndex);
    await _load();
  }
}

/// Provides the playlist notifier for state management.
final playlistNotifierProvider =
    StateNotifierProvider<PlaylistNotifier, AsyncValue<List<Playlist>>>((ref) {
      final repository = ref.watch(playlistRepositoryProvider);
      return PlaylistNotifier(repository);
    });
