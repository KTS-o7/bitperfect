import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:bitperfect/core/constants/app_defaults.dart';
import 'package:bitperfect/features/library/data/history_repository.dart';
import 'package:bitperfect/features/search/domain/track.dart';
export 'package:bitperfect/features/library/data/history_repository.dart'
    show HistoryEntry;

/// Singleton history repository instance.
final historyRepositoryProvider = Provider<HistoryRepository>((ref) {
  return HistoryRepository();
});

/// Maximum history entries (uses centralized constant).
const _maxHistoryEntries = AppDefaults.maxHistoryEntries;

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
  Future<void> record(Track track) async {
    // Save to repository (async, fire-and-forget for responsiveness)
    // Use catchError to avoid silent failures
    _repository.record(track).catchError((e) {
      debugPrint('[BitPerfect] Failed to save history: $e');
    });

    // Update state incrementally
    final entry = HistoryEntry(track: track);

    // Remove existing entry for this track (dedup) and add at front
    final updated = state.where((e) => e.track.id != track.id).toList();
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

  /// Refreshes the history list from the repository.
  Future<void> refresh() async {
    await _load();
  }
}

/// The main history state provider.
final historyProvider =
    StateNotifierProvider<HistoryNotifier, List<HistoryEntry>>((ref) {
      return HistoryNotifier(ref.watch(historyRepositoryProvider));
    });
