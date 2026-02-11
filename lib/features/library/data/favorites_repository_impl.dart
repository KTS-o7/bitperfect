import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'package:bitperfect/features/library/domain/favorites_repository.dart';
import 'package:bitperfect/features/search/domain/track.dart';

/// Hive-backed implementation of [FavoritesRepository].
///
/// Stores full track JSON keyed by track ID (as string). No TTL — favorites
/// persist forever until explicitly removed.
class FavoritesRepositoryImpl implements FavoritesRepository {
  static const String _boxName = 'favorites';
  late Box<String> _box;
  bool _initialised = false;

  @override
  Future<void> init() async {
    if (_initialised) return;
    _box = await Hive.openBox<String>(_boxName);
    _initialised = true;
  }

  @override
  Future<List<Track>> getAll() async {
    await init();
    final tracks = <Track>[];
    for (final key in _box.keys) {
      final raw = _box.get(key);
      if (raw == null) continue;
      try {
        final json = jsonDecode(raw) as Map<String, dynamic>;
        tracks.add(Track.fromJson(json));
      } catch (e) {
        // Skip corrupt entries but log for debugging.
        debugPrint('[BitPerfect] Corrupt favorites entry at $key: $e');
      }
    }
    return tracks;
  }

  @override
  Future<void> add(Track track) async {
    await init();
    await _box.put(track.id.toString(), jsonEncode(track.toJson()));
  }

  @override
  Future<void> remove(int trackId) async {
    await init();
    await _box.delete(trackId.toString());
  }

  @override
  Future<bool> isFavorite(int trackId) async {
    await init();
    return _box.containsKey(trackId.toString());
  }
}
