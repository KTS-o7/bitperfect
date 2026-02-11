import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'package:bitperfect/features/downloads/data/download_record.dart';
import 'package:bitperfect/features/downloads/data/downloads_repository.dart';
import 'package:bitperfect/features/downloads/domain/download_status.dart';
import 'package:bitperfect/features/player/data/stream_datasource.dart';
import 'package:bitperfect/features/search/domain/track.dart';

/// Callback type for download progress updates.
///
/// Parameters:
/// - [trackId]: The ID of the track being downloaded.
/// - [progress]: Progress value from 0.0 to 1.0.
/// - [downloadedBytes]: Number of bytes downloaded so far.
/// - [totalBytes]: Total file size in bytes (0 if unknown).
typedef DownloadProgressCallback =
    void Function(
      int trackId,
      double progress,
      int downloadedBytes,
      int totalBytes,
    );

/// Service that handles downloading tracks for offline playback.
///
/// This service:
/// - Resolves stream URLs using [StreamRemoteDatasource].
/// - Downloads files using [Dio] with progress tracking.
/// - Manages [CancelToken]s for cancellation support.
/// - Updates [DownloadsRepository] with progress and status changes.
///
/// Usage:
/// ```dart
/// final service = DownloadService(repository, datasource, dio);
/// service.onProgress = (trackId, progress, downloaded, total) {
///   print('Track $trackId: ${(progress * 100).toStringAsFixed(1)}%');
/// };
/// final record = await service.queueDownload(track, 'LOSSLESS');
/// await service.startDownload(record.trackId);
/// ```
class DownloadService {
  DownloadService(this._repository, this._streamDatasource, this._dio);

  final DownloadsRepository _repository;
  final StreamRemoteDatasource _streamDatasource;
  final Dio _dio;

  /// Callback invoked when download progress changes.
  DownloadProgressCallback? onProgress;

  /// Active downloads keyed by track ID.
  final Map<int, CancelToken> _activeDownloads = {};

  /// Last reported progress percentage for each track (used for throttling).
  final Map<int, int> _lastReportedProgress = {};

  /// Progress update interval: update repository every 5%.
  static const int _progressUpdateIntervalPercent = 5;

  // ---------------------------------------------------------------------------
  // Public API
  // ---------------------------------------------------------------------------

  /// Creates a download record and queues it for download.
  ///
  /// Returns the created [DownloadRecord] in pending status.
  /// The record is persisted to the repository but download doesn't start
  /// until [startDownload] is called.
  ///
  /// Throws [ArgumentError] if the track is already downloaded or queued.
  Future<DownloadRecord> queueDownload(Track track, String quality) async {
    // Check if already exists
    final existing = await _repository.getByTrackId(track.id);
    if (existing != null) {
      if (existing.status == DownloadStatus.completed) {
        throw ArgumentError('Track ${track.id} is already downloaded');
      }
      if (existing.isActive) {
        throw ArgumentError(
          'Track ${track.id} is already queued or downloading',
        );
      }
      // Re-queue failed/cancelled/paused downloads
      final requeued = existing.copyWith(
        status: DownloadStatus.pending,
        progress: 0.0,
        downloadedBytes: 0,
        clearErrorMessage: true,
      );
      await _repository.update(requeued);
      debugPrint('[BitPerfect] Re-queued download for track ${track.id}');
      return requeued;
    }

    // Generate file path
    final filePath = await _generateFilePath(track, quality);

    // Create new record
    final record = DownloadRecord.fromTrack(
      track: track,
      filePath: filePath,
      quality: quality,
    );

    await _repository.add(record);
    debugPrint('[BitPerfect] Queued download for track ${track.id}: $filePath');
    return record;
  }

  /// Starts downloading the track with the given [trackId].
  ///
  /// Resolves the stream URL, downloads the file with progress tracking,
  /// and updates the repository with status changes.
  ///
  /// Throws if the track is not found in the repository or already downloading.
  Future<void> startDownload(int trackId) async {
    final record = await _repository.getByTrackId(trackId);
    if (record == null) {
      throw ArgumentError('No download record found for track $trackId');
    }

    if (_activeDownloads.containsKey(trackId)) {
      debugPrint('[BitPerfect] Track $trackId is already downloading');
      return;
    }

    // Mark as downloading
    final downloadingRecord = record.copyWith(
      status: DownloadStatus.downloading,
    );
    await _repository.update(downloadingRecord);

    // Create cancel token for this download
    final cancelToken = CancelToken();
    _activeDownloads[trackId] = cancelToken;
    _lastReportedProgress[trackId] = 0;

    try {
      // Resolve stream URL
      debugPrint('[BitPerfect] Resolving stream URL for track $trackId...');
      final manifest = await _streamDatasource.resolveStreamUrl(
        trackId,
        record.quality,
      );

      debugPrint('[BitPerfect] Starting download: ${manifest.url}');

      // Ensure download directory exists
      final file = File(record.filePath);
      await file.parent.create(recursive: true);

      // Delete any existing partial file from a previous failed attempt
      if (await file.exists()) {
        await file.delete();
        debugPrint(
          '[BitPerfect] Deleted existing partial file before download',
        );
      }

      // Download with progress tracking
      await _dio.download(
        manifest.url,
        record.filePath,
        cancelToken: cancelToken,
        onReceiveProgress: (received, total) {
          _handleProgress(trackId, received, total);
        },
      );

      // Get final file size
      final fileSize = await file.length();

      // Mark as completed
      final completedRecord = record.copyWith(
        status: DownloadStatus.completed,
        progress: 1.0,
        fileSize: fileSize,
        downloadedBytes: fileSize,
        completedAt: DateTime.now(),
      );
      await _repository.update(completedRecord);

      debugPrint('[BitPerfect] Download completed for track $trackId');
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) {
        debugPrint('[BitPerfect] Download cancelled for track $trackId');
        // Ensure status is set to cancelled (may not be if cancelled during URL resolution)
        final currentRecord = await _repository.getByTrackId(trackId);
        if (currentRecord != null &&
            currentRecord.status == DownloadStatus.downloading) {
          await _repository.update(
            currentRecord.copyWith(status: DownloadStatus.cancelled),
          );
        }
      } else {
        debugPrint('[BitPerfect] Download failed for track $trackId: $e');
        // Re-fetch current record to get latest state (not stale reference)
        final currentRecord = await _repository.getByTrackId(trackId);
        if (currentRecord != null) {
          final failedRecord = currentRecord.copyWith(
            status: DownloadStatus.failed,
            errorMessage: e.message ?? 'Download failed',
          );
          await _repository.update(failedRecord);
        }
      }
    } catch (e) {
      debugPrint('[BitPerfect] Download error for track $trackId: $e');
      // Re-fetch current record to get latest state (not stale reference)
      final currentRecord = await _repository.getByTrackId(trackId);
      if (currentRecord != null) {
        final failedRecord = currentRecord.copyWith(
          status: DownloadStatus.failed,
          errorMessage: e.toString(),
        );
        await _repository.update(failedRecord);
      }
    } finally {
      _activeDownloads.remove(trackId);
      _lastReportedProgress.remove(trackId);
    }
  }

  /// Cancels an active download and deletes any partial file.
  ///
  /// If the download is not active, this method has no effect.
  Future<void> cancelDownload(int trackId) async {
    final cancelToken = _activeDownloads[trackId];
    if (cancelToken != null && !cancelToken.isCancelled) {
      cancelToken.cancel('User cancelled download');
    }

    // Update status
    final record = await _repository.getByTrackId(trackId);
    if (record != null) {
      final cancelledRecord = record.copyWith(status: DownloadStatus.cancelled);
      await _repository.update(cancelledRecord);

      // Delete partial file
      await _deletePartialFile(record.filePath);
    }

    _activeDownloads.remove(trackId);
    _lastReportedProgress.remove(trackId);
    debugPrint('[BitPerfect] Cancelled download for track $trackId');
  }

  /// Pauses an active download.
  ///
  /// Currently this cancels the download and marks it as paused.
  /// Progress is reset to 0 since we don't support byte-range resume yet.
  /// The partial file is deleted to avoid corruption issues.
  Future<void> pauseDownload(int trackId) async {
    final cancelToken = _activeDownloads[trackId];
    if (cancelToken != null && !cancelToken.isCancelled) {
      cancelToken.cancel('User paused download');
    }

    // Update status to paused and reset progress
    // Since we don't support byte-range resume, keeping progress would be misleading
    final record = await _repository.getByTrackId(trackId);
    if (record != null) {
      // Delete partial file since we can't resume from it
      await _deletePartialFile(record.filePath);

      final pausedRecord = record.copyWith(
        status: DownloadStatus.paused,
        progress: 0.0,
        downloadedBytes: 0,
      );
      await _repository.update(pausedRecord);
    }

    _activeDownloads.remove(trackId);
    _lastReportedProgress.remove(trackId);
    debugPrint('[BitPerfect] Paused download for track $trackId');
  }

  /// Returns true if the track is currently being downloaded.
  bool isDownloading(int trackId) {
    final cancelToken = _activeDownloads[trackId];
    return cancelToken != null && !cancelToken.isCancelled;
  }

  /// Cancels all active downloads.
  Future<void> cancelAll() async {
    final trackIds = _activeDownloads.keys.toList();
    for (final trackId in trackIds) {
      await cancelDownload(trackId);
    }
    debugPrint('[BitPerfect] Cancelled all downloads');
  }

  /// Disposes of resources and cancels any active downloads.
  Future<void> dispose() async {
    await cancelAll();
    debugPrint('[BitPerfect] DownloadService disposed');
  }

  // ---------------------------------------------------------------------------
  // Private helpers
  // ---------------------------------------------------------------------------

  /// Handles download progress updates.
  ///
  /// Updates the repository periodically (every 5%) to avoid excessive writes.
  /// Always invokes the [onProgress] callback if set.
  void _handleProgress(int trackId, int received, int total) {
    // Clamp progress to 0.0-1.0 range in case server reports incorrect content-length
    final progress = total > 0 ? (received / total).clamp(0.0, 1.0) : 0.0;
    final progressPercent = (progress * 100).round();

    // Always invoke callback
    onProgress?.call(trackId, progress, received, total);

    // Update repository every 5%
    final lastReported = _lastReportedProgress[trackId] ?? 0;
    if (progressPercent - lastReported >= _progressUpdateIntervalPercent) {
      _lastReportedProgress[trackId] = progressPercent;
      _updateProgressInRepository(trackId, progress, received, total);
    }
  }

  /// Updates progress in the repository.
  Future<void> _updateProgressInRepository(
    int trackId,
    double progress,
    int downloadedBytes,
    int totalBytes,
  ) async {
    final record = await _repository.getByTrackId(trackId);
    if (record != null && record.status == DownloadStatus.downloading) {
      final updatedRecord = record.copyWith(
        progress: progress,
        downloadedBytes: downloadedBytes,
        fileSize: totalBytes,
      );
      await _repository.update(updatedRecord);
    }
  }

  /// Generates a file path for the download.
  ///
  /// Format: `{documentsDir}/downloads/{trackId}_{artist}_{title}.{ext}`
  /// Extension: `.flac` for lossless, `.m4a` for lossy.
  Future<String> _generateFilePath(Track track, String quality) async {
    final documentsDir = await getApplicationDocumentsDirectory();
    final downloadsDir = Directory('${documentsDir.path}/downloads');

    // Sanitize artist and title for filename
    final artist = _sanitizeFilename(track.primaryArtist);
    final title = _sanitizeFilename(track.title);

    // Determine extension based on quality
    final extension = _isLosslessQuality(quality) ? 'flac' : 'm4a';

    return '${downloadsDir.path}/${track.id}_${artist}_$title.$extension';
  }

  /// Sanitizes a string for use in a filename.
  ///
  /// Removes/replaces characters that are invalid in filenames.
  /// Truncates to 50 characters max.
  String _sanitizeFilename(String name) {
    final sanitized = name
        .replaceAll(RegExp(r'[<>:"/\\|?*]'), '_')
        .replaceAll(RegExp(r'\s+'), '_')
        .toLowerCase();
    // Truncate after sanitization to use correct length
    final maxLength = sanitized.length.clamp(0, 50);
    return sanitized.substring(0, maxLength);
  }

  /// Returns true if the quality tier is lossless.
  bool _isLosslessQuality(String quality) {
    final upper = quality.toUpperCase();
    return upper.contains('LOSSLESS') || upper.contains('FLAC');
  }

  /// Deletes a partial file if it exists.
  Future<void> _deletePartialFile(String filePath) async {
    try {
      final file = File(filePath);
      if (await file.exists()) {
        await file.delete();
        debugPrint('[BitPerfect] Deleted partial file: $filePath');
      }
    } catch (e) {
      debugPrint('[BitPerfect] Failed to delete partial file $filePath: $e');
    }
  }
}
