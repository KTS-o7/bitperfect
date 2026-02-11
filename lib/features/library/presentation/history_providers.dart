import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:bitperfect/features/library/data/history_repository.dart';
import 'package:bitperfect/features/search/domain/track.dart';
export 'package:bitperfect/features/library/data/history_repository.dart'
    show HistoryEntry;

/// Singleton history repository instance.
final historyRepositoryProvider = Provider<HistoryRepository>((ref) {
  return HistoryRepository();
});

/// Maximum history entries (must match HistoryRepository._maxEntries).
const _maxHistoryEntries = 200;

/// Manages the play history state.
///
/// Optimized to update state incrementally instead of re-reading from Hive.
class HistoryNotifier extends StateNotifier<List<HistoryEntry>> {
  HistoryNotifier(this._repository) : super([]) {
    _load();
  }

  final HistoryRepository _repository;

  Future<void> _load() async {
    try {
      await _repository.init();
      state = await _repository.getAll();
    } catch (e) {
      debugPrint('[BitPerfect] Failed to load history: $e');
      state = []; // Gracefully degrade to empty list
    }
  }

  /// Records a track play and updates state incrementally.
  ///
  /// This avoids re-reading the entire history from Hive on every play.
  Future<void> record(dynamic track) async {
    // Save to repository (async, fire-and-forget for responsiveness)
    // Use catchError to avoid silent failures
    _repository.record(track).catchError((e) {
      debugPrint('[BitPerfect] Failed to save history: $e');
    });

    // Update state incrementally
    final typedTrack = track as Track;
    final entry = HistoryEntry(track: typedTrack);

    // Remove existing entry for this track (dedup) and add at front
    final updated = state.where((e) => e.track.id != typedTrack.id).toList();
    updated.insert(0, entry);

    // Cap at max entries
    if (updated.length > _maxHistoryEntries) {
      state = updated.sublist(0, _maxHistoryEntries);
    } else {
      state = updated;
    }
  }

  /// Clears all history.
  Future<void> clear() async {
    await _repository.clear();
    state = [];
  }
}

/// The main history state provider.
final historyProvider =
    StateNotifierProvider<HistoryNotifier, List<HistoryEntry>>((ref) {
      return HistoryNotifier(ref.watch(historyRepositoryProvider));
    });
