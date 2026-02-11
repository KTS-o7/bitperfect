import 'dart:async';
import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:bitperfect/core/network/failover_client.dart';
import 'package:bitperfect/features/downloads/data/download_record.dart';
import 'package:bitperfect/features/downloads/data/download_service.dart';
import 'package:bitperfect/features/downloads/data/downloads_repository.dart';
import 'package:bitperfect/features/downloads/domain/download_status.dart';
import 'package:bitperfect/features/player/data/stream_datasource.dart';
import 'package:bitperfect/features/player/presentation/audio_player_provider.dart';
import 'package:bitperfect/features/search/domain/track.dart';

// ---------------------------------------------------------------------------
// Infrastructure providers
// ---------------------------------------------------------------------------

/// Singleton [DownloadsRepository] for managing download records in Hive.
final downloadsRepositoryProvider = Provider<DownloadsRepository>((ref) {
  return DownloadsRepository();
});

/// [DownloadService] for managing download operations.
///
/// Uses:
/// - [DownloadsRepository] for persistence
/// - [StreamRemoteDatasource] with a new [FailoverClient] for stream URL resolution
/// - [Dio] for HTTP downloads with progress tracking
///
/// The service is disposed when the provider is disposed to cancel any
/// active downloads.
final downloadServiceProvider = Provider<DownloadService>((ref) {
  final repository = ref.watch(downloadsRepositoryProvider);
  final datasource = StreamRemoteDatasource(FailoverClient());
  final dio = Dio();

  final service = DownloadService(repository, datasource, dio);

  ref.onDispose(() {
    service.dispose();
  });

  return service;
});

// ---------------------------------------------------------------------------
// Downloads state model
// ---------------------------------------------------------------------------

/// Immutable snapshot of the downloads state.
class DownloadsState {
  const DownloadsState({
    this.downloads = const [],
    this.isLoading = false,
    this.error,
  });

  /// List of all download records.
  final List<DownloadRecord> downloads;

  /// Whether the initial load is in progress.
  final bool isLoading;

  /// Error message if load failed.
  final String? error;

  // ---------------------------------------------------------------------------
  // Computed getters
  // ---------------------------------------------------------------------------

  /// Returns all completed downloads.
  List<DownloadRecord> get completed =>
      downloads.where((r) => r.status == DownloadStatus.completed).toList();

  /// Returns all downloads currently in progress (pending or downloading).
  List<DownloadRecord> get inProgress =>
      downloads.where((r) => r.isActive).toList();

  /// Returns all failed downloads.
  List<DownloadRecord> get failed =>
      downloads.where((r) => r.status == DownloadStatus.failed).toList();

  /// Returns the total size in bytes of all completed downloads.
  int get totalSize {
    int total = 0;
    for (final record in downloads) {
      if (record.status == DownloadStatus.completed) {
        total += record.fileSize;
      }
    }
    return total;
  }

  // ---------------------------------------------------------------------------
  // copyWith
  // ---------------------------------------------------------------------------

  /// Returns a copy with the given fields replaced.
  DownloadsState copyWith({
    List<DownloadRecord>? downloads,
    bool? isLoading,
    String? error,
    bool clearError = false,
  }) {
    return DownloadsState(
      downloads: downloads ?? this.downloads,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

// ---------------------------------------------------------------------------
// Downloads state notifier
// ---------------------------------------------------------------------------

/// Manages the downloads state, including loading, progress tracking, and
/// operations like download, cancel, retry, and delete.
///
/// The notifier:
/// 1. Loads downloads from the repository on init
/// 2. Sets up progress callbacks on the download service
/// 3. Watches the repository for changes
/// 4. Resumes pending downloads on startup
class DownloadsNotifier extends StateNotifier<DownloadsState> {
  DownloadsNotifier({
    required DownloadsRepository repository,
    required DownloadService service,
    required Ref ref,
  }) : _repository = repository,
       _service = service,
       _ref = ref,
       super(const DownloadsState()) {
    _init();
  }

  final DownloadsRepository _repository;
  final DownloadService _service;
  final Ref _ref;

  /// Subscription to repository changes.
  StreamSubscription<dynamic>? _watchSubscription;

  /// In-memory progress map for active downloads (not persisted every update).
  final Map<int, double> _progressMap = {};

  /// In-memory bytes map for active downloads.
  final Map<int, int> _bytesMap = {};

  /// In-memory total size map for active downloads.
  final Map<int, int> _totalBytesMap = {};

  /// Timer for debouncing progress state updates.
  Timer? _progressUpdateTimer;

  /// Whether a progress update is pending.
  bool _progressUpdatePending = false;

  /// Maximum concurrent downloads when resuming.
  static const int _maxConcurrentDownloads = 3;

  // ---------------------------------------------------------------------------
  // Initialization
  // ---------------------------------------------------------------------------

  Future<void> _init() async {
    // Set up progress callback
    _service.onProgress = _onProgress;

    // Load downloads from repository
    await _loadDownloads();

    // Watch for changes
    _setupWatcher();

    // Resume pending downloads
    await _resumePendingDownloads();
  }

  /// Loads all downloads from the repository.
  Future<void> _loadDownloads() async {
    state = state.copyWith(isLoading: true, clearError: true);

    try {
      await _repository.init();
      final downloads = await _repository.getAll();
      state = DownloadsState(downloads: downloads);
    } catch (e) {
      debugPrint('[BitPerfect] Failed to load downloads: $e');
      state = state.copyWith(
        isLoading: false,
        error: 'Failed to load downloads',
      );
    }
  }

  /// Sets up a watcher on the repository to update state when records change.
  void _setupWatcher() {
    try {
      _watchSubscription = _repository.watch().listen(
        (_) {
          // Reload downloads when repository changes
          _refreshFromRepository();
        },
        onError: (Object e) {
          debugPrint('[BitPerfect] Downloads watch stream error: $e');
        },
      );
    } catch (e) {
      debugPrint('[BitPerfect] Failed to set up downloads watcher: $e');
    }
  }

  /// Refreshes the state from the repository.
  Future<void> _refreshFromRepository() async {
    try {
      final downloads = await _repository.getAll();
      if (mounted) {
        state = state.copyWith(downloads: downloads);
      }
    } catch (e) {
      debugPrint('[BitPerfect] Failed to refresh downloads: $e');
    }
  }

  /// Resumes any downloads that were pending or downloading when the app closed.
  ///
  /// Limits concurrency to [_maxConcurrentDownloads] to avoid overwhelming
  /// the device with too many simultaneous network requests.
  Future<void> _resumePendingDownloads() async {
    final pending = state.downloads.where((r) => r.isActive).toList();

    if (pending.isEmpty) return;

    debugPrint(
      '[BitPerfect] Resuming ${pending.length} pending downloads '
      '(max $_maxConcurrentDownloads concurrent)',
    );

    // Process in batches to limit concurrency
    for (int i = 0; i < pending.length; i += _maxConcurrentDownloads) {
      final batch = pending.sublist(
        i,
        math.min(i + _maxConcurrentDownloads, pending.length),
      );

      // Start batch concurrently and wait for all to complete before next batch
      await Future.wait(
        batch.map((record) async {
          debugPrint(
            '[BitPerfect] Resuming download for track ${record.trackId}',
          );
          try {
            await _service.startDownload(record.trackId);
          } catch (e) {
            debugPrint(
              '[BitPerfect] Failed to resume download for track ${record.trackId}: $e',
            );
          }
        }),
      );
    }
  }

  /// Handles progress updates from the download service.
  ///
  /// Progress updates are stored in memory maps and debounced to avoid
  /// race conditions from rapid updates arriving faster than state updates.
  void _onProgress(
    int trackId,
    double progress,
    int downloadedBytes,
    int totalBytes,
  ) {
    if (!mounted) return;

    // When download completes, immediately flush and clear progress data
    // to avoid stale state updates after completion
    if (progress >= 1.0) {
      _progressUpdateTimer?.cancel();
      _progressUpdatePending = false;
      _clearProgressMaps(trackId);
      return;
    }

    // Store in memory maps (fast, no race condition)
    _progressMap[trackId] = progress;
    _bytesMap[trackId] = downloadedBytes;
    if (totalBytes > 0) {
      _totalBytesMap[trackId] = totalBytes;
    }

    // Debounce state updates to avoid race conditions
    _progressUpdatePending = true;
    _progressUpdateTimer?.cancel();
    _progressUpdateTimer = Timer(const Duration(milliseconds: 100), () {
      if (!mounted || !_progressUpdatePending) return;
      _progressUpdatePending = false;
      _flushProgressToState();
    });
  }

  /// Flushes all in-memory progress to state in a single update.
  void _flushProgressToState() {
    if (!mounted) return;

    final updatedDownloads = state.downloads.map((record) {
      final progress = _progressMap[record.trackId];
      if (progress != null) {
        return record.copyWith(
          progress: progress,
          downloadedBytes: _bytesMap[record.trackId] ?? record.downloadedBytes,
          fileSize: _totalBytesMap[record.trackId] ?? record.fileSize,
        );
      }
      return record;
    }).toList();

    state = state.copyWith(downloads: updatedDownloads);
  }

  /// Clears all in-memory progress data for a track.
  void _clearProgressMaps(int trackId) {
    _progressMap.remove(trackId);
    _bytesMap.remove(trackId);
    _totalBytesMap.remove(trackId);
  }

  // ---------------------------------------------------------------------------
  // Public API
  // ---------------------------------------------------------------------------

  /// Downloads a track using the user's preferred quality setting.
  ///
  /// Queues the track for download and starts the download immediately.
  /// Returns true if the download was queued successfully, false otherwise.
  Future<bool> download(Track track) async {
    try {
      final quality = _ref.read(qualityPreferenceProvider).apiValue;
      final record = await _service.queueDownload(track, quality);

      // Check if we're re-queueing an existing record (avoid duplicates)
      final existingIndex = state.downloads.indexWhere(
        (r) => r.trackId == track.id,
      );

      if (existingIndex >= 0) {
        // Replace existing record
        final updatedDownloads = [...state.downloads];
        updatedDownloads[existingIndex] = record;
        state = state.copyWith(downloads: updatedDownloads);
      } else {
        // Add new record
        state = state.copyWith(downloads: [...state.downloads, record]);
      }

      // Start the download
      _service.startDownload(track.id).catchError((e) {
        debugPrint('[BitPerfect] Download failed for track ${track.id}: $e');
      });

      return true;
    } on ArgumentError catch (e) {
      debugPrint('[BitPerfect] Cannot download track: $e');
      return false;
    } catch (e) {
      debugPrint('[BitPerfect] Failed to queue download: $e');
      return false;
    }
  }

  /// Cancels an active download.
  Future<void> cancel(int trackId) async {
    try {
      await _service.cancelDownload(trackId);
      _clearProgressMaps(trackId);
    } catch (e) {
      debugPrint('[BitPerfect] Failed to cancel download: $e');
    }
  }

  /// Retries a failed or cancelled download.
  Future<void> retry(int trackId) async {
    try {
      final record = await _repository.getByTrackId(trackId);
      if (record == null) {
        debugPrint('[BitPerfect] No record found for track $trackId');
        return;
      }

      if (!record.canResume) {
        debugPrint('[BitPerfect] Track $trackId cannot be retried');
        return;
      }

      // Re-queue and start the download
      final requeued = record.copyWith(
        status: DownloadStatus.pending,
        progress: 0.0,
        downloadedBytes: 0,
        clearErrorMessage: true,
      );
      await _repository.update(requeued);

      // Update local state immediately to avoid UI delay
      if (mounted) {
        final updatedDownloads = state.downloads.map((r) {
          return r.trackId == trackId ? requeued : r;
        }).toList();
        state = state.copyWith(downloads: updatedDownloads);
      }

      _service.startDownload(trackId).catchError((e) {
        debugPrint('[BitPerfect] Retry failed for track $trackId: $e');
      });
    } catch (e) {
      debugPrint('[BitPerfect] Failed to retry download: $e');
    }
  }

  /// Deletes a download record and its associated file.
  Future<void> delete(int trackId) async {
    try {
      // Cancel if active
      if (_service.isDownloading(trackId)) {
        await _service.cancelDownload(trackId);
      }

      await _repository.delete(trackId);
      _clearProgressMaps(trackId);

      // Update state immediately
      state = state.copyWith(
        downloads: state.downloads.where((r) => r.trackId != trackId).toList(),
      );
    } catch (e) {
      debugPrint('[BitPerfect] Failed to delete download: $e');
    }
  }

  /// Deletes all downloads and their associated files.
  Future<void> deleteAll() async {
    try {
      // Cancel all active downloads first
      await _service.cancelAll();

      await _repository.deleteAll();
      _progressMap.clear();
      _bytesMap.clear();
      _totalBytesMap.clear();

      state = const DownloadsState();
    } catch (e) {
      debugPrint('[BitPerfect] Failed to delete all downloads: $e');
    }
  }

  /// Returns true if the track has been successfully downloaded.
  bool isDownloaded(int trackId) {
    final record = state.downloads
        .where((r) => r.trackId == trackId)
        .firstOrNull;
    return record?.status == DownloadStatus.completed;
  }

  /// Returns true if the track is currently being downloaded.
  bool isDownloading(int trackId) {
    return _service.isDownloading(trackId);
  }

  /// Returns the current download progress for a track (0.0 to 1.0).
  ///
  /// Returns 0.0 if the track is not being downloaded.
  double getProgress(int trackId) {
    return _progressMap[trackId] ?? 0.0;
  }

  /// Returns the local file path for a downloaded track.
  ///
  /// Returns null if the track is not downloaded or the file doesn't exist.
  Future<String?> getLocalPath(int trackId) async {
    return _repository.getLocalPath(trackId);
  }

  /// Refreshes the downloads list from the repository.
  Future<void> refresh() async {
    await _loadDownloads();
  }

  @override
  void dispose() {
    _watchSubscription?.cancel();
    _progressUpdateTimer?.cancel();
    super.dispose();
  }
}

// ---------------------------------------------------------------------------
// Downloads provider
// ---------------------------------------------------------------------------

/// The main downloads state provider.
///
/// Widgets watch this to render the downloads UI.
final downloadsProvider =
    StateNotifierProvider<DownloadsNotifier, DownloadsState>((ref) {
      final repository = ref.watch(downloadsRepositoryProvider);
      final service = ref.watch(downloadServiceProvider);
      return DownloadsNotifier(
        repository: repository,
        service: service,
        ref: ref,
      );
    });

// ---------------------------------------------------------------------------
// Family providers for individual track status
// ---------------------------------------------------------------------------

/// Returns true if the given track has been successfully downloaded.
final isTrackDownloadedProvider = Provider.family<bool, int>((ref, trackId) {
  final state = ref.watch(downloadsProvider);
  final record = state.downloads.where((r) => r.trackId == trackId).firstOrNull;
  return record != null && record.status == DownloadStatus.completed;
});

/// Returns the download status for a track, or null if not found.
final trackDownloadStatusProvider = Provider.family<DownloadStatus?, int>((
  ref,
  trackId,
) {
  final state = ref.watch(downloadsProvider);
  final record = state.downloads.where((r) => r.trackId == trackId).firstOrNull;
  return record?.status;
});

/// Returns the download progress for a track (0.0 to 1.0).
///
/// Returns 0.0 if the track is not found or not downloading.
final trackDownloadProgressProvider = Provider.family<double, int>((
  ref,
  trackId,
) {
  final state = ref.watch(downloadsProvider);
  final record = state.downloads.where((r) => r.trackId == trackId).firstOrNull;
  return record?.progress ?? 0.0;
});
