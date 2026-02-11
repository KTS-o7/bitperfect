import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'package:bitperfect/core/constants/app_defaults.dart';
import 'package:bitperfect/features/search/domain/track.dart';

/// A single play history entry: a track + the timestamp it was played.
class HistoryEntry {
  HistoryEntry({required this.track, DateTime? playedAt})
    : playedAt = playedAt ?? DateTime.now();

  final Track track;
  final DateTime playedAt;

  Map<String, dynamic> toJson() => {
    'track': track.toJson(),
    'playedAt': playedAt.millisecondsSinceEpoch,
  };

  factory HistoryEntry.fromJson(Map<String, dynamic> json) => HistoryEntry(
    track: Track.fromJson(json['track'] as Map<String, dynamic>),
    playedAt: DateTime.fromMillisecondsSinceEpoch(json['playedAt'] as int),
  );
}

/// Hive-backed play history, append-only with dedup and a 200-entry cap.
///
/// Most recent entries are stored first (index 0 = newest).
class HistoryRepository {
  static const String _boxName = 'play_history';
  static const int _maxEntries = AppDefaults.maxHistoryEntries;

  late Box<String> _box;
  bool _initialised = false;

  Future<void> init() async {
    if (_initialised) return;
    _box = await Hive.openBox<String>(_boxName);
    _initialised = true;
  }

  /// Records a track play. If the track was the most recent entry, it's
  /// moved to the top with an updated timestamp (dedup).
  Future<void> record(Track track) async {
    await init();

    // Remove existing entry for this track (dedup).
    final existingKey = _findKey(track.id);
    if (existingKey != null) {
      await _box.delete(existingKey);
    }

    // Add new entry at the front. We use a timestamp-based key for ordering.
    final entry = HistoryEntry(track: track);
    final key = '${DateTime.now().microsecondsSinceEpoch}_${track.id}';
    await _box.put(key, jsonEncode(entry.toJson()));

    // Cap at max entries — remove oldest if over limit.
    if (_box.length > _maxEntries) {
      final keys = _box.keys.toList();
      // Keys are timestamp-sorted; the earliest keys are oldest.
      final toRemove = keys.sublist(0, keys.length - _maxEntries);
      for (final k in toRemove) {
        await _box.delete(k);
      }
    }
  }

  /// Returns all history entries, most recent first.
  Future<List<HistoryEntry>> getAll() async {
    await init();
    final entries = <HistoryEntry>[];
    // Iterate in reverse to get newest first.
    final keys = _box.keys.toList().reversed;
    for (final key in keys) {
      final raw = _box.get(key);
      if (raw == null) continue;
      try {
        entries.add(
          HistoryEntry.fromJson(jsonDecode(raw) as Map<String, dynamic>),
        );
      } catch (e) {
        // Skip corrupt entries but log for debugging.
        debugPrint('[BitPerfect] Corrupt history entry at $key: $e');
      }
    }
    return entries;
  }

  /// Clears all history.
  Future<void> clear() async {
    await init();
    await _box.clear();
  }

  String? _findKey(int trackId) {
    final suffix = '_$trackId';
    for (final key in _box.keys) {
      if (key.toString().endsWith(suffix)) return key.toString();
    }
    return null;
  }
}
