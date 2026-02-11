import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'package:bitperfect/features/playlists/data/playlist.dart';
import 'package:bitperfect/features/search/domain/track.dart';

/// Repository for storing and retrieving user playlists.
///
/// Uses Hive for persistent local storage.
class PlaylistRepository {
  static const String _boxName = 'playlists';

  late Box<Playlist> _box;
  bool _initialized = false;

  /// Initializes the Hive box. Called lazily on first access.
  Future<void> init() async {
    if (_initialized) return;
    _box = await Hive.openBox<Playlist>(_boxName);
    _initialized = true;
  }

  /// Returns all playlists, sorted by most recently updated.
  Future<List<Playlist>> getAll() async {
    await init();
    final playlists = _box.values.toList();
    playlists.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return playlists;
  }

  /// Returns a playlist by ID, or null if not found.
  Future<Playlist?> getById(String id) async {
    await init();
    try {
      return _box.values.firstWhere((p) => p.id == id);
    } catch (e) {
      debugPrint('[BitPerfect] Playlist not found for id=$id: $e');
      return null;
    }
  }

  /// Creates a new playlist with the given name.
  Future<Playlist> create(String name, {String? description}) async {
    await init();
    final playlist = Playlist(name: name, description: description);
    await _box.put(playlist.id, playlist);
    return playlist;
  }

  /// Saves (updates) an existing playlist.
  Future<void> save(Playlist playlist) async {
    await init();
    playlist.updatedAt = DateTime.now();
    await _box.put(playlist.id, playlist);
  }

  /// Deletes a playlist by ID.
  Future<void> delete(String id) async {
    await init();
    await _box.delete(id);
  }

  /// Renames a playlist.
  Future<void> rename(String id, String newName) async {
    final playlist = await getById(id);
    if (playlist == null) return;
    playlist.name = newName;
    await save(playlist);
  }

  /// Adds a track to a playlist.
  Future<void> addTrackToPlaylist(String playlistId, Track track) async {
    final playlist = await getById(playlistId);
    if (playlist == null) return;
    playlist.addTrack(track);
    await save(playlist);
  }

  /// Removes a track from a playlist.
  Future<void> removeTrackFromPlaylist(String playlistId, int trackId) async {
    final playlist = await getById(playlistId);
    if (playlist == null) return;
    playlist.removeTrack(trackId);
    await save(playlist);
  }

  /// Reorders tracks within a playlist.
  Future<void> reorderTracks(
    String playlistId,
    int oldIndex,
    int newIndex,
  ) async {
    final playlist = await getById(playlistId);
    if (playlist == null) return;
    playlist.reorderTracks(oldIndex, newIndex);
    await save(playlist);
  }

  /// Returns the total number of playlists.
  Future<int> count() async {
    await init();
    return _box.length;
  }

  /// Clears all playlists (use with caution).
  Future<void> clear() async {
    await init();
    await _box.clear();
  }

  /// Closes the Hive box. Call when the repository is no longer needed.
  Future<void> dispose() async {
    if (_initialized && _box.isOpen) {
      await _box.close();
      _initialized = false;
    }
  }
}
