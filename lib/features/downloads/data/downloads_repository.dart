import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'package:bitperfect/features/downloads/data/download_record.dart';
import 'package:bitperfect/features/downloads/domain/download_status.dart';

/// Repository for managing download records in Hive.
///
/// Handles persistence of download metadata and cleanup of downloaded files.
/// Uses [DownloadRecord] with TypeAdapter storage for efficient typed access.
class DownloadsRepository {
  static const String _boxName = 'downloads';
  late Box<DownloadRecord> _box;
  bool _initialised = false;

  // ---------------------------------------------------------------------------
  // Initialization
  // ---------------------------------------------------------------------------

  /// Initializes the Hive box for downloads.
  ///
  /// Must be called before any other operations. Safe to call multiple times.
  Future<void> init() async {
    if (_initialised) return;
    _box = await Hive.openBox<DownloadRecord>(_boxName);
    _initialised = true;
  }

  // ---------------------------------------------------------------------------
  // Read Operations
  // ---------------------------------------------------------------------------

  /// Returns all download records.
  ///
  /// Includes records in any status (pending, completed, failed, etc.).
  Future<List<DownloadRecord>> getAll() async {
    await init();
    return _box.values.toList();
  }

  /// Returns the download record for a specific track, if it exists.
  Future<DownloadRecord?> getByTrackId(int trackId) async {
    await init();
    return _box.get(trackId.toString());
  }

  /// Checks if a track has been successfully downloaded.
  ///
  /// Returns true only if the record exists AND has completed status.
  Future<bool> isDownloaded(int trackId) async {
    await init();
    final record = _box.get(trackId.toString());
    return record != null && record.status == DownloadStatus.completed;
  }

  /// Returns the local file path for a downloaded track.
  ///
  /// Returns null if:
  /// - No record exists for the track ID
  /// - Download is not completed
  /// - Downloaded file no longer exists on disk
  Future<String?> getLocalPath(int trackId) async {
    await init();
    final record = _box.get(trackId.toString());
    if (record == null || record.status != DownloadStatus.completed) {
      return null;
    }

    // Verify the file still exists on disk
    final file = File(record.filePath);
    if (!await file.exists()) {
      debugPrint('[BitPerfect] Downloaded file missing: ${record.filePath}');
      return null;
    }

    return record.filePath;
  }

  /// Returns all completed downloads.
  ///
  /// Useful for displaying the offline library.
  Future<List<DownloadRecord>> getCompleted() async {
    await init();
    return _box.values
        .where((record) => record.status == DownloadStatus.completed)
        .toList();
  }

  /// Returns all downloads currently in progress (pending or downloading).
  ///
  /// Useful for showing active download queue.
  Future<List<DownloadRecord>> getInProgress() async {
    await init();
    return _box.values.where((record) => record.isActive).toList();
  }

  /// Calculates the total size in bytes of all completed downloads.
  ///
  /// Returns 0 if no downloads exist or all sizes are unknown.
  Future<int> getTotalSize() async {
    await init();
    int total = 0;
    for (final record in _box.values) {
      if (record.status == DownloadStatus.completed) {
        total += record.fileSize;
      }
    }
    return total;
  }

  // ---------------------------------------------------------------------------
  // Write Operations
  // ---------------------------------------------------------------------------

  /// Adds a new download record.
  ///
  /// Uses trackId as the key for efficient lookups.
  Future<void> add(DownloadRecord record) async {
    await init();
    await _box.put(record.trackId.toString(), record);
  }

  /// Updates an existing download record.
  ///
  /// The record must have the same trackId as an existing record.
  Future<void> update(DownloadRecord record) async {
    await init();
    await _box.put(record.trackId.toString(), record);
  }

  /// Deletes a download record and its associated file.
  ///
  /// Safely handles cases where the file no longer exists.
  Future<void> delete(int trackId) async {
    await init();
    final record = _box.get(trackId.toString());
    if (record != null) {
      // Delete the downloaded file if it exists
      await _deleteFile(record.filePath);
      await _box.delete(trackId.toString());
    }
  }

  /// Deletes all download records and their associated files.
  ///
  /// Use with caution - this removes all offline content.
  Future<void> deleteAll() async {
    await init();

    // Delete all files first
    for (final record in _box.values) {
      await _deleteFile(record.filePath);
    }

    // Clear the box
    await _box.clear();
  }

  // ---------------------------------------------------------------------------
  // Reactive Updates
  // ---------------------------------------------------------------------------

  /// Returns a stream of box change events for reactive UI updates.
  ///
  /// Emits an event whenever a record is added, updated, or deleted.
  /// The stream emits [BoxEvent] objects containing the key, value, and deleted flag.
  ///
  /// Note: Returns an empty stream if not yet initialized. The caller should
  /// ensure [init] has been called first for proper operation.
  Stream<BoxEvent> watch() {
    // Return empty stream if not initialized to avoid throwing
    // This is consistent with other methods that auto-init
    if (!_initialised) {
      debugPrint(
        '[BitPerfect] DownloadsRepository.watch() called before init(), '
        'returning empty stream',
      );
      return const Stream.empty();
    }
    return _box.watch();
  }

  // ---------------------------------------------------------------------------
  // Private Helpers
  // ---------------------------------------------------------------------------

  /// Deletes a file from disk, logging any errors.
  Future<void> _deleteFile(String filePath) async {
    try {
      final file = File(filePath);
      if (await file.exists()) {
        await file.delete();
        debugPrint('[BitPerfect] Deleted download file: $filePath');
      }
    } catch (e) {
      debugPrint('[BitPerfect] Failed to delete file $filePath: $e');
      // Continue with record deletion even if file deletion fails
    }
  }
}
