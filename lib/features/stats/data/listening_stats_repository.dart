import 'package:hive_flutter/hive_flutter.dart';

import 'package:bitperfect/features/stats/data/listening_record.dart';

/// Repository for storing and retrieving listening records.
///
/// Uses Hive for persistent storage. Records older than [retentionDays]
/// are automatically aggregated into daily summaries to prevent database bloat
/// while preserving meaningful statistics.
class ListeningStatsRepository {
  static const String _boxName = 'listening_stats';
  static const String _aggregatedBoxName = 'listening_stats_aggregated';

  /// Number of days to keep detailed records. Older records are aggregated.
  /// Default: 90 days (~3 months of detailed data).
  static const int retentionDays = 90;

  /// Maximum number of detailed records before triggering cleanup.
  /// This is a safety limit to prevent runaway storage growth.
  static const int maxDetailedRecords = 10000;

  late Box<ListeningRecord> _box;
  late Box<AggregatedDayStats> _aggregatedBox;
  bool _initialised = false;

  /// Initializes the Hive boxes. Call this once at app startup.
  Future<void> init() async {
    if (_initialised) return;
    _box = await Hive.openBox<ListeningRecord>(_boxName);
    _aggregatedBox = await Hive.openBox<AggregatedDayStats>(_aggregatedBoxName);
    _initialised = true;

    // Run cleanup in background after init
    _maybeRunCleanup();
  }

  /// Checks if cleanup is needed and runs it in background.
  Future<void> _maybeRunCleanup() async {
    // Only cleanup if we have significant records
    if (_box.length > maxDetailedRecords ~/ 2) {
      await aggregateOldRecords();
    }
  }

  /// Records a listening session.
  Future<void> record(ListeningRecord record) async {
    await init();
    await _box.add(record);
  }

  /// Returns all listening records, oldest first.
  Future<List<ListeningRecord>> getAll() async {
    await init();
    return _box.values.toList();
  }

  /// Returns records within a date range (inclusive).
  Future<List<ListeningRecord>> getInRange(DateTime start, DateTime end) async {
    await init();
    return _box.values.where((record) {
      return record.timestamp.isAfter(
            start.subtract(const Duration(seconds: 1)),
          ) &&
          record.timestamp.isBefore(end.add(const Duration(seconds: 1)));
    }).toList();
  }

  /// Returns records from the last N days.
  Future<List<ListeningRecord>> getLastDays(int days) async {
    final start = DateTime.now().subtract(Duration(days: days));
    final end = DateTime.now();
    return getInRange(start, end);
  }

  /// Returns records for a specific track.
  Future<List<ListeningRecord>> getForTrack(int trackId) async {
    await init();
    return _box.values.where((r) => r.trackId == trackId).toList();
  }

  /// Returns records for a specific artist.
  Future<List<ListeningRecord>> getForArtist(int artistId) async {
    await init();
    return _box.values.where((r) => r.artistId == artistId).toList();
  }

  /// Returns the total number of records.
  Future<int> count() async {
    await init();
    return _box.length;
  }

  /// Clears all listening records.
  Future<void> clear() async {
    await init();
    await _box.clear();
  }

  /// Returns the date of the oldest record, or null if empty.
  Future<DateTime?> getOldestRecordDate() async {
    await init();
    if (_box.isEmpty) return null;

    DateTime? oldest;
    for (final record in _box.values) {
      if (oldest == null || record.timestamp.isBefore(oldest)) {
        oldest = record.timestamp;
      }
    }
    return oldest;
  }

  /// Returns distinct dates (days) on which the user listened.
  Future<Set<DateTime>> getDistinctListeningDays() async {
    await init();
    final days = <DateTime>{};

    // From detailed records
    for (final record in _box.values) {
      days.add(
        DateTime(
          record.timestamp.year,
          record.timestamp.month,
          record.timestamp.day,
        ),
      );
    }

    // From aggregated records
    for (final agg in _aggregatedBox.values) {
      days.add(agg.date);
    }

    return days;
  }

  // ---------------------------------------------------------------------------
  // Data Retention & Aggregation
  // ---------------------------------------------------------------------------

  /// Aggregates detailed records older than [retentionDays] into daily summaries.
  ///
  /// This reduces storage while preserving key statistics. Run periodically
  /// (e.g., on app startup) to manage database size.
  ///
  /// Returns the number of records aggregated.
  Future<int> aggregateOldRecords() async {
    await init();

    final cutoffDate = DateTime.now().subtract(Duration(days: retentionDays));
    final cutoff = DateTime(cutoffDate.year, cutoffDate.month, cutoffDate.day);

    // Group old records by day
    final recordsByDay = <DateTime, List<ListeningRecord>>{};
    final keysToDelete = <dynamic>[];

    for (int i = 0; i < _box.length; i++) {
      final record = _box.getAt(i);
      if (record == null) continue;

      final recordDate = DateTime(
        record.timestamp.year,
        record.timestamp.month,
        record.timestamp.day,
      );

      if (recordDate.isBefore(cutoff)) {
        recordsByDay.putIfAbsent(recordDate, () => []).add(record);
        keysToDelete.add(_box.keyAt(i));
      }
    }

    if (recordsByDay.isEmpty) return 0;

    // Aggregate each day and save
    for (final entry in recordsByDay.entries) {
      final date = entry.key;
      final records = entry.value;

      // Check if we already have aggregated data for this day
      final existingKey = _aggregatedBox.keys.cast<dynamic>().firstWhere((key) {
        final existing = _aggregatedBox.get(key);
        return existing != null &&
            existing.date.year == date.year &&
            existing.date.month == date.month &&
            existing.date.day == date.day;
      }, orElse: () => null);

      if (existingKey != null) {
        // Merge with existing aggregated data
        final existing = _aggregatedBox.get(existingKey)!;
        final newRecords = records;

        // Create combined aggregation
        // Note: This is a simplified merge - we sum totals and keep the higher top counts
        final combined = AggregatedDayStats(
          date: date,
          totalListenedSeconds:
              existing.totalListenedSeconds +
              newRecords.fold(0, (sum, r) => sum + r.listenedSeconds),
          tracksPlayed: existing.tracksPlayed + newRecords.length,
          tracksCompleted:
              existing.tracksCompleted +
              newRecords.where((r) => r.completedFully).length,
          topArtistId: existing.topArtistId,
          topArtistName: existing.topArtistName,
          topArtistPlayCount: existing.topArtistPlayCount,
          topTrackId: existing.topTrackId,
          topTrackTitle: existing.topTrackTitle,
          topTrackPlayCount: existing.topTrackPlayCount,
          topAlbumId: existing.topAlbumId,
          topAlbumTitle: existing.topAlbumTitle,
          topAlbumPlayCount: existing.topAlbumPlayCount,
        );

        await _aggregatedBox.put(existingKey, combined);
      } else {
        // Create new aggregation
        final aggregated = AggregatedDayStats.fromRecords(date, records);
        await _aggregatedBox.add(aggregated);
      }
    }

    // Delete the detailed records
    for (final key in keysToDelete) {
      await _box.delete(key);
    }

    // Compact the box to reclaim space
    await _box.compact();

    return keysToDelete.length;
  }

  /// Returns all aggregated day statistics.
  Future<List<AggregatedDayStats>> getAggregatedStats() async {
    await init();
    return _aggregatedBox.values.toList();
  }

  /// Returns the total number of detailed records.
  Future<int> detailedRecordCount() async {
    await init();
    return _box.length;
  }

  /// Returns the total number of aggregated day records.
  Future<int> aggregatedDayCount() async {
    await init();
    return _aggregatedBox.length;
  }

  /// Calculates lifetime total listening time (from both detailed and aggregated).
  Future<int> getLifetimeListeningSeconds() async {
    await init();

    int total = 0;

    // From detailed records
    for (final record in _box.values) {
      total += record.listenedSeconds;
    }

    // From aggregated records
    for (final agg in _aggregatedBox.values) {
      total += agg.totalListenedSeconds;
    }

    return total;
  }

  /// Calculates lifetime total tracks played (from both detailed and aggregated).
  Future<int> getLifetimeTracksPlayed() async {
    await init();

    int total = _box.length;

    // From aggregated records
    for (final agg in _aggregatedBox.values) {
      total += agg.tracksPlayed;
    }

    return total;
  }

  /// Clears all aggregated data (use with caution).
  Future<void> clearAggregated() async {
    await init();
    await _aggregatedBox.clear();
  }

  /// Returns storage statistics for the user.
  Future<StorageStats> getStorageStats() async {
    await init();
    return StorageStats(
      detailedRecords: _box.length,
      aggregatedDays: _aggregatedBox.length,
      retentionDays: retentionDays,
      oldestDetailedRecord: await getOldestRecordDate(),
    );
  }
}

/// Storage statistics for the listening stats database.
class StorageStats {
  const StorageStats({
    required this.detailedRecords,
    required this.aggregatedDays,
    required this.retentionDays,
    this.oldestDetailedRecord,
  });

  final int detailedRecords;
  final int aggregatedDays;
  final int retentionDays;
  final DateTime? oldestDetailedRecord;

  /// Estimated storage usage (rough estimate).
  int get estimatedBytes =>
      (detailedRecords * 200) + // ~200 bytes per detailed record
      (aggregatedDays * 150); // ~150 bytes per aggregated day

  String get formattedSize {
    final bytes = estimatedBytes;
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}
