# Download Feature Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Allow users to download tracks for offline playback with download progress tracking, queue management, and seamless integration with the existing player.

**Architecture:** 
- Downloads stored in app's documents directory with Hive metadata tracking
- Background download service using Dio with progress callbacks
- Player checks for local file before streaming
- Downloads page accessible from bottom nav (replace one icon or add to settings)

**Tech Stack:** 
- Dio (download with progress)
- Hive (download metadata persistence)
- path_provider (documents directory)
- Riverpod (state management)
- just_audio (already supports local files)

---

## Prerequisites

Before starting, ensure you understand:
- Feature structure pattern: `lib/features/{name}/data/`, `domain/`, `presentation/`
- Hive TypeAdapter pattern (see `lib/features/stats/data/listening_record.dart`)
- Riverpod StateNotifier pattern (see `lib/features/library/presentation/favorites_providers.dart`)
- Track model structure (`lib/features/search/domain/track.dart`)

---

## Task 1: Create Download Status Enum

**Files:**
- Create: `lib/features/downloads/domain/download_status.dart`

**Step 1: Create the domain directory and status enum**

```dart
/// Status of a download task.
enum DownloadStatus {
  /// Waiting in queue to start downloading.
  pending,

  /// Currently downloading.
  downloading,

  /// Download paused by user.
  paused,

  /// Download completed successfully.
  completed,

  /// Download failed with error.
  failed,

  /// Download cancelled by user.
  cancelled,
}
```

**Step 2: Verify file created**

Run: `ls lib/features/downloads/domain/`
Expected: `download_status.dart`

---

## Task 2: Create Download Record Model

**Files:**
- Create: `lib/features/downloads/data/download_record.dart`
- Reference: `lib/features/search/domain/track.dart` (for Track model)
- Reference: `lib/features/stats/data/listening_record.dart` (for TypeAdapter pattern)

**Step 1: Create the data directory and model file**

```dart
import 'dart:convert';

import 'package:hive_flutter/hive_flutter.dart';

import 'package:bitperfect/features/downloads/domain/download_status.dart';
import 'package:bitperfect/features/search/domain/track.dart';

/// A record of a downloaded track stored in Hive.
///
/// Stores track metadata, file path, download status, and progress.
class DownloadRecord extends HiveObject {
  DownloadRecord({
    required this.trackId,
    required this.trackJson,
    required this.filePath,
    required this.quality,
    required this.status,
    this.progress = 0.0,
    this.fileSize = 0,
    this.downloadedBytes = 0,
    this.errorMessage,
    DateTime? createdAt,
    DateTime? completedAt,
  })  : createdAt = createdAt ?? DateTime.now(),
        completedAt = completedAt;

  /// Track ID (used as Hive key).
  final int trackId;

  /// Track metadata serialized as JSON string.
  final String trackJson;

  /// Local file path where the audio is stored.
  final String filePath;

  /// Quality tier used for download (e.g., 'LOSSLESS', 'HIGH').
  final String quality;

  /// Current download status.
  DownloadStatus status;

  /// Download progress (0.0 to 1.0).
  double progress;

  /// Total file size in bytes.
  int fileSize;

  /// Bytes downloaded so far.
  int downloadedBytes;

  /// Error message if download failed.
  String? errorMessage;

  /// When the download was queued.
  final DateTime createdAt;

  /// When the download completed (null if not completed).
  DateTime? completedAt;

  /// Deserialize track from stored JSON.
  Track get track => Track.fromJson(jsonDecode(trackJson) as Map<String, dynamic>);

  /// Create a DownloadRecord from a Track.
  factory DownloadRecord.fromTrack({
    required Track track,
    required String filePath,
    required String quality,
  }) {
    return DownloadRecord(
      trackId: track.id,
      trackJson: jsonEncode(track.toJson()),
      filePath: filePath,
      quality: quality,
      status: DownloadStatus.pending,
    );
  }

  /// Copy with updated fields.
  DownloadRecord copyWith({
    DownloadStatus? status,
    double? progress,
    int? fileSize,
    int? downloadedBytes,
    String? errorMessage,
    DateTime? completedAt,
    bool clearError = false,
  }) {
    return DownloadRecord(
      trackId: trackId,
      trackJson: trackJson,
      filePath: filePath,
      quality: quality,
      status: status ?? this.status,
      progress: progress ?? this.progress,
      fileSize: fileSize ?? this.fileSize,
      downloadedBytes: downloadedBytes ?? this.downloadedBytes,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      createdAt: createdAt,
      completedAt: completedAt ?? this.completedAt,
    );
  }
}

/// Hive TypeAdapter for DownloadRecord.
/// TypeId: 20 (keeping distance from existing adapters 10, 11, 12)
class DownloadRecordAdapter extends TypeAdapter<DownloadRecord> {
  @override
  final int typeId = 20;

  @override
  DownloadRecord read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return DownloadRecord(
      trackId: fields[0] as int,
      trackJson: fields[1] as String,
      filePath: fields[2] as String,
      quality: fields[3] as String,
      status: DownloadStatus.values[fields[4] as int],
      progress: fields[5] as double,
      fileSize: fields[6] as int,
      downloadedBytes: fields[7] as int,
      errorMessage: fields[8] as String?,
      createdAt: DateTime.fromMillisecondsSinceEpoch(fields[9] as int),
      completedAt: fields[10] != null
          ? DateTime.fromMillisecondsSinceEpoch(fields[10] as int)
          : null,
    );
  }

  @override
  void write(BinaryWriter writer, DownloadRecord obj) {
    writer
      ..writeByte(11) // number of fields
      ..writeByte(0)
      ..write(obj.trackId)
      ..writeByte(1)
      ..write(obj.trackJson)
      ..writeByte(2)
      ..write(obj.filePath)
      ..writeByte(3)
      ..write(obj.quality)
      ..writeByte(4)
      ..write(obj.status.index)
      ..writeByte(5)
      ..write(obj.progress)
      ..writeByte(6)
      ..write(obj.fileSize)
      ..writeByte(7)
      ..write(obj.downloadedBytes)
      ..writeByte(8)
      ..write(obj.errorMessage)
      ..writeByte(9)
      ..write(obj.createdAt.millisecondsSinceEpoch)
      ..writeByte(10)
      ..write(obj.completedAt?.millisecondsSinceEpoch);
  }
}
```

**Step 2: Verify file syntax**

Run: `flutter analyze lib/features/downloads/data/download_record.dart`
Expected: No issues found

---

## Task 3: Create Downloads Repository

**Files:**
- Create: `lib/features/downloads/data/downloads_repository.dart`
- Reference: `lib/features/library/data/favorites_repository_impl.dart` (for Hive pattern)

**Step 1: Create the repository**

```dart
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'package:bitperfect/features/downloads/data/download_record.dart';
import 'package:bitperfect/features/downloads/domain/download_status.dart';

/// Repository for managing download records in Hive.
class DownloadsRepository {
  static const String _boxName = 'downloads';
  Box<DownloadRecord>? _box;
  bool _initialized = false;

  /// Initialize the Hive box.
  Future<void> init() async {
    if (_initialized) return;
    _box = await Hive.openBox<DownloadRecord>(_boxName);
    _initialized = true;
  }

  /// Get all download records.
  Future<List<DownloadRecord>> getAll() async {
    await init();
    return _box!.values.toList();
  }

  /// Get download record by track ID.
  Future<DownloadRecord?> getByTrackId(int trackId) async {
    await init();
    return _box!.get(trackId.toString());
  }

  /// Check if a track is downloaded (completed status).
  Future<bool> isDownloaded(int trackId) async {
    final record = await getByTrackId(trackId);
    return record?.status == DownloadStatus.completed;
  }

  /// Get the local file path for a downloaded track.
  Future<String?> getLocalPath(int trackId) async {
    final record = await getByTrackId(trackId);
    if (record?.status == DownloadStatus.completed) {
      // Verify file still exists
      final file = File(record!.filePath);
      if (await file.exists()) {
        return record.filePath;
      }
      // File was deleted externally, clean up record
      await delete(trackId);
    }
    return null;
  }

  /// Add a new download record.
  Future<void> add(DownloadRecord record) async {
    await init();
    await _box!.put(record.trackId.toString(), record);
  }

  /// Update an existing download record.
  Future<void> update(DownloadRecord record) async {
    await init();
    await _box!.put(record.trackId.toString(), record);
  }

  /// Delete a download record and its file.
  Future<void> delete(int trackId) async {
    await init();
    final record = _box!.get(trackId.toString());
    if (record != null) {
      // Delete the file
      try {
        final file = File(record.filePath);
        if (await file.exists()) {
          await file.delete();
          debugPrint('[BitPerfect] Deleted file: ${record.filePath}');
        }
      } catch (e) {
        debugPrint('[BitPerfect] Failed to delete file: $e');
      }
      // Delete the record
      await _box!.delete(trackId.toString());
    }
  }

  /// Delete all downloads.
  Future<void> deleteAll() async {
    await init();
    final records = _box!.values.toList();
    for (final record in records) {
      try {
        final file = File(record.filePath);
        if (await file.exists()) {
          await file.delete();
        }
      } catch (e) {
        debugPrint('[BitPerfect] Failed to delete file: $e');
      }
    }
    await _box!.clear();
  }

  /// Get all completed downloads.
  Future<List<DownloadRecord>> getCompleted() async {
    await init();
    return _box!.values
        .where((r) => r.status == DownloadStatus.completed)
        .toList();
  }

  /// Get all pending/downloading records.
  Future<List<DownloadRecord>> getInProgress() async {
    await init();
    return _box!.values
        .where((r) =>
            r.status == DownloadStatus.pending ||
            r.status == DownloadStatus.downloading)
        .toList();
  }

  /// Calculate total size of all downloads in bytes.
  Future<int> getTotalSize() async {
    await init();
    int total = 0;
    for (final record in _box!.values) {
      if (record.status == DownloadStatus.completed) {
        total += record.fileSize;
      }
    }
    return total;
  }

  /// Stream of changes for reactive UI.
  Stream<BoxEvent> watch() {
    if (_box == null) {
      throw StateError('Repository not initialized');
    }
    return _box!.watch();
  }
}
```

**Step 2: Verify file syntax**

Run: `flutter analyze lib/features/downloads/data/downloads_repository.dart`
Expected: No issues found

---

## Task 4: Create Download Service

**Files:**
- Create: `lib/features/downloads/data/download_service.dart`
- Reference: `lib/core/network/failover_client.dart` (for Dio patterns)
- Reference: `lib/features/player/data/stream_datasource.dart` (for stream URL resolution)

**Step 1: Create the download service**

```dart
import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'package:bitperfect/core/constants/api_constants.dart';
import 'package:bitperfect/core/network/failover_client.dart';
import 'package:bitperfect/features/downloads/data/download_record.dart';
import 'package:bitperfect/features/downloads/data/downloads_repository.dart';
import 'package:bitperfect/features/downloads/domain/download_status.dart';
import 'package:bitperfect/features/player/data/stream_datasource.dart';
import 'package:bitperfect/features/search/domain/track.dart';

/// Callback for download progress updates.
typedef DownloadProgressCallback = void Function(
  int trackId,
  double progress,
  int downloadedBytes,
  int totalBytes,
);

/// Service for downloading tracks.
class DownloadService {
  DownloadService({
    required DownloadsRepository repository,
    required StreamRemoteDatasource streamDatasource,
    Dio? dio,
  })  : _repository = repository,
        _streamDatasource = streamDatasource,
        _dio = dio ?? Dio();

  final DownloadsRepository _repository;
  final StreamRemoteDatasource _streamDatasource;
  final Dio _dio;

  /// Active download cancel tokens, keyed by track ID.
  final Map<int, CancelToken> _cancelTokens = {};

  /// Progress callback.
  DownloadProgressCallback? onProgress;

  /// Get the downloads directory.
  Future<Directory> _getDownloadsDir() async {
    final appDir = await getApplicationDocumentsDirectory();
    final downloadsDir = Directory('${appDir.path}/downloads');
    if (!await downloadsDir.exists()) {
      await downloadsDir.create(recursive: true);
    }
    return downloadsDir;
  }

  /// Generate a unique filename for a track.
  String _generateFilename(Track track, String quality, String extension) {
    // Sanitize filename: remove special characters
    final sanitizedTitle = track.title
        .replaceAll(RegExp(r'[<>:"/\\|?*]'), '_')
        .replaceAll(RegExp(r'\s+'), '_');
    final sanitizedArtist = track.primaryArtist
        .replaceAll(RegExp(r'[<>:"/\\|?*]'), '_')
        .replaceAll(RegExp(r'\s+'), '_');
    return '${track.id}_${sanitizedArtist}_$sanitizedTitle.$extension';
  }

  /// Queue a track for download.
  Future<DownloadRecord> queueDownload({
    required Track track,
    required String quality,
  }) async {
    // Check if already downloaded or in progress
    final existing = await _repository.getByTrackId(track.id);
    if (existing != null) {
      if (existing.status == DownloadStatus.completed) {
        debugPrint('[BitPerfect] Track ${track.id} already downloaded');
        return existing;
      }
      if (existing.status == DownloadStatus.downloading ||
          existing.status == DownloadStatus.pending) {
        debugPrint('[BitPerfect] Track ${track.id} already in queue');
        return existing;
      }
      // Failed or cancelled - allow re-download
      await _repository.delete(track.id);
    }

    // Determine file extension based on quality
    final extension = quality.contains('LOSSLESS') ? 'flac' : 'm4a';
    final downloadsDir = await _getDownloadsDir();
    final filename = _generateFilename(track, quality, extension);
    final filePath = '${downloadsDir.path}/$filename';

    // Create download record
    final record = DownloadRecord.fromTrack(
      track: track,
      filePath: filePath,
      quality: quality,
    );

    await _repository.add(record);
    debugPrint('[BitPerfect] Queued download: ${track.title}');
    return record;
  }

  /// Start downloading a queued track.
  Future<void> startDownload(int trackId) async {
    final record = await _repository.getByTrackId(trackId);
    if (record == null) {
      debugPrint('[BitPerfect] No download record for track $trackId');
      return;
    }

    if (record.status == DownloadStatus.completed) {
      debugPrint('[BitPerfect] Track $trackId already downloaded');
      return;
    }

    // Update status to downloading
    final downloadingRecord = record.copyWith(
      status: DownloadStatus.downloading,
      progress: 0.0,
      clearError: true,
    );
    await _repository.update(downloadingRecord);

    try {
      // Resolve stream URL
      debugPrint('[BitPerfect] Resolving stream URL for track $trackId');
      final manifest = await _streamDatasource.resolveStreamUrl(
        trackId,
        record.quality,
      );

      // Create cancel token
      final cancelToken = CancelToken();
      _cancelTokens[trackId] = cancelToken;

      // Download file
      debugPrint('[BitPerfect] Starting download: ${manifest.url}');
      await _dio.download(
        manifest.url,
        record.filePath,
        cancelToken: cancelToken,
        onReceiveProgress: (received, total) {
          if (total > 0) {
            final progress = received / total;
            onProgress?.call(trackId, progress, received, total);

            // Update record periodically (every 5%)
            final currentProgress = (progress * 100).floor();
            final lastProgress = (record.progress * 100).floor();
            if (currentProgress > lastProgress && currentProgress % 5 == 0) {
              _updateProgress(trackId, progress, received, total);
            }
          }
        },
      );

      // Download complete
      _cancelTokens.remove(trackId);
      final file = File(record.filePath);
      final fileSize = await file.length();

      final completedRecord = record.copyWith(
        status: DownloadStatus.completed,
        progress: 1.0,
        fileSize: fileSize,
        downloadedBytes: fileSize,
        completedAt: DateTime.now(),
      );
      await _repository.update(completedRecord);
      debugPrint('[BitPerfect] Download complete: ${record.track.title}');
    } on DioException catch (e) {
      _cancelTokens.remove(trackId);
      if (e.type == DioExceptionType.cancel) {
        debugPrint('[BitPerfect] Download cancelled: $trackId');
        return; // Status already updated by cancel()
      }

      final errorMessage = e.message ?? 'Download failed';
      debugPrint('[BitPerfect] Download failed: $errorMessage');
      final failedRecord = record.copyWith(
        status: DownloadStatus.failed,
        errorMessage: errorMessage,
      );
      await _repository.update(failedRecord);
    } catch (e) {
      _cancelTokens.remove(trackId);
      debugPrint('[BitPerfect] Download failed: $e');
      final failedRecord = record.copyWith(
        status: DownloadStatus.failed,
        errorMessage: e.toString(),
      );
      await _repository.update(failedRecord);
    }
  }

  /// Update progress in repository (debounced).
  Future<void> _updateProgress(
    int trackId,
    double progress,
    int downloadedBytes,
    int totalBytes,
  ) async {
    final record = await _repository.getByTrackId(trackId);
    if (record != null && record.status == DownloadStatus.downloading) {
      final updated = record.copyWith(
        progress: progress,
        downloadedBytes: downloadedBytes,
        fileSize: totalBytes,
      );
      await _repository.update(updated);
    }
  }

  /// Cancel a download in progress.
  Future<void> cancelDownload(int trackId) async {
    final cancelToken = _cancelTokens[trackId];
    if (cancelToken != null && !cancelToken.isCancelled) {
      cancelToken.cancel('Download cancelled by user');
    }
    _cancelTokens.remove(trackId);

    final record = await _repository.getByTrackId(trackId);
    if (record != null) {
      final cancelled = record.copyWith(status: DownloadStatus.cancelled);
      await _repository.update(cancelled);

      // Delete partial file
      try {
        final file = File(record.filePath);
        if (await file.exists()) {
          await file.delete();
        }
      } catch (e) {
        debugPrint('[BitPerfect] Failed to delete partial file: $e');
      }
    }
  }

  /// Pause a download (for future implementation).
  Future<void> pauseDownload(int trackId) async {
    // Currently just cancels - true pause/resume would need range requests
    await cancelDownload(trackId);
    final record = await _repository.getByTrackId(trackId);
    if (record != null) {
      final paused = record.copyWith(status: DownloadStatus.paused);
      await _repository.update(paused);
    }
  }

  /// Check if a track is currently downloading.
  bool isDownloading(int trackId) {
    return _cancelTokens.containsKey(trackId);
  }

  /// Cancel all active downloads.
  Future<void> cancelAll() async {
    for (final entry in _cancelTokens.entries) {
      entry.value.cancel('All downloads cancelled');
    }
    _cancelTokens.clear();

    final inProgress = await _repository.getInProgress();
    for (final record in inProgress) {
      final cancelled = record.copyWith(status: DownloadStatus.cancelled);
      await _repository.update(cancelled);
    }
  }

  /// Dispose resources.
  void dispose() {
    cancelAll();
    _dio.close();
  }
}
```

**Step 2: Verify file syntax**

Run: `flutter analyze lib/features/downloads/data/download_service.dart`
Expected: No issues found

---

## Task 5: Register Hive Adapter in main.dart

**Files:**
- Modify: `lib/main.dart:43-45` (add adapter registration)

**Step 1: Add import**

Add after line 18 (`import 'package:bitperfect/features/playlists/data/playlist.dart';`):

```dart
import 'package:bitperfect/features/downloads/data/download_record.dart';
```

**Step 2: Register adapter**

Add after line 45 (`Hive.registerAdapter(PlaylistAdapter());`):

```dart
Hive.registerAdapter(DownloadRecordAdapter());
```

**Step 3: Verify file syntax**

Run: `flutter analyze lib/main.dart`
Expected: No issues found

---

## Task 6: Create Downloads Providers

**Files:**
- Create: `lib/features/downloads/presentation/downloads_providers.dart`
- Reference: `lib/features/library/presentation/favorites_providers.dart` (for StateNotifier pattern)

**Step 1: Create the providers file**

```dart
import 'dart:async';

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

/// Repository provider (singleton).
final downloadsRepositoryProvider = Provider<DownloadsRepository>((ref) {
  return DownloadsRepository();
});

/// Download service provider.
final downloadServiceProvider = Provider<DownloadService>((ref) {
  final repository = ref.watch(downloadsRepositoryProvider);
  final client = FailoverClient();
  final streamDatasource = StreamRemoteDatasource(client);

  final service = DownloadService(
    repository: repository,
    streamDatasource: streamDatasource,
  );

  ref.onDispose(() {
    service.dispose();
  });

  return service;
});

/// State for the downloads list.
class DownloadsState {
  const DownloadsState({
    this.downloads = const [],
    this.isLoading = false,
    this.error,
  });

  final List<DownloadRecord> downloads;
  final bool isLoading;
  final String? error;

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

  /// Get completed downloads.
  List<DownloadRecord> get completed =>
      downloads.where((d) => d.status == DownloadStatus.completed).toList();

  /// Get in-progress downloads.
  List<DownloadRecord> get inProgress => downloads
      .where((d) =>
          d.status == DownloadStatus.pending ||
          d.status == DownloadStatus.downloading)
      .toList();

  /// Get failed downloads.
  List<DownloadRecord> get failed =>
      downloads.where((d) => d.status == DownloadStatus.failed).toList();

  /// Total size of completed downloads in bytes.
  int get totalSize => completed.fold(0, (sum, d) => sum + d.fileSize);
}

/// StateNotifier for downloads management.
class DownloadsNotifier extends StateNotifier<DownloadsState> {
  DownloadsNotifier({
    required DownloadsRepository repository,
    required DownloadService service,
    required Ref ref,
  })  : _repository = repository,
        _service = service,
        _ref = ref,
        super(const DownloadsState(isLoading: true)) {
    _init();
  }

  final DownloadsRepository _repository;
  final DownloadService _service;
  final Ref _ref;
  StreamSubscription? _watchSubscription;

  Future<void> _init() async {
    try {
      await _repository.init();
      await _loadDownloads();

      // Set up progress callback
      _service.onProgress = _onProgress;

      // Watch for changes
      _watchSubscription = _repository.watch().listen((_) {
        _loadDownloads();
      });

      // Resume any pending downloads
      await _resumePendingDownloads();
    } catch (e) {
      debugPrint('[BitPerfect] Failed to init downloads: $e');
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  Future<void> _loadDownloads() async {
    try {
      final downloads = await _repository.getAll();
      // Sort: in-progress first, then completed by date
      downloads.sort((a, b) {
        if (a.status == DownloadStatus.downloading &&
            b.status != DownloadStatus.downloading) {
          return -1;
        }
        if (b.status == DownloadStatus.downloading &&
            a.status != DownloadStatus.downloading) {
          return 1;
        }
        if (a.status == DownloadStatus.pending &&
            b.status != DownloadStatus.pending) {
          return -1;
        }
        if (b.status == DownloadStatus.pending &&
            a.status != DownloadStatus.pending) {
          return 1;
        }
        return b.createdAt.compareTo(a.createdAt);
      });
      state = state.copyWith(downloads: downloads, isLoading: false);
    } catch (e) {
      debugPrint('[BitPerfect] Failed to load downloads: $e');
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  void _onProgress(
    int trackId,
    double progress,
    int downloadedBytes,
    int totalBytes,
  ) {
    // Update state for UI
    final index = state.downloads.indexWhere((d) => d.trackId == trackId);
    if (index >= 0) {
      final updated = state.downloads[index].copyWith(
        progress: progress,
        downloadedBytes: downloadedBytes,
        fileSize: totalBytes,
      );
      final newList = List<DownloadRecord>.from(state.downloads);
      newList[index] = updated;
      state = state.copyWith(downloads: newList);
    }
  }

  Future<void> _resumePendingDownloads() async {
    final pending = state.inProgress;
    for (final record in pending) {
      if (record.status == DownloadStatus.pending ||
          record.status == DownloadStatus.downloading) {
        // Don't await - start all in parallel
        _service.startDownload(record.trackId);
      }
    }
  }

  /// Download a track.
  Future<bool> download(Track track) async {
    try {
      final quality = _ref.read(qualityPreferenceProvider);
      final record = await _service.queueDownload(
        track: track,
        quality: quality,
      );
      await _loadDownloads();

      // Start download immediately
      _service.startDownload(record.trackId);
      return true;
    } catch (e) {
      debugPrint('[BitPerfect] Failed to queue download: $e');
      state = state.copyWith(error: 'Failed to start download');
      return false;
    }
  }

  /// Cancel a download.
  Future<void> cancel(int trackId) async {
    try {
      await _service.cancelDownload(trackId);
      await _loadDownloads();
    } catch (e) {
      debugPrint('[BitPerfect] Failed to cancel download: $e');
    }
  }

  /// Retry a failed download.
  Future<void> retry(int trackId) async {
    final record = state.downloads.firstWhere(
      (d) => d.trackId == trackId,
      orElse: () => throw StateError('Download not found'),
    );
    await download(record.track);
  }

  /// Delete a download.
  Future<void> delete(int trackId) async {
    try {
      await _service.cancelDownload(trackId); // Cancel if in progress
      await _repository.delete(trackId);
      await _loadDownloads();
    } catch (e) {
      debugPrint('[BitPerfect] Failed to delete download: $e');
      state = state.copyWith(error: 'Failed to delete download');
    }
  }

  /// Delete all downloads.
  Future<void> deleteAll() async {
    try {
      await _service.cancelAll();
      await _repository.deleteAll();
      await _loadDownloads();
    } catch (e) {
      debugPrint('[BitPerfect] Failed to delete all downloads: $e');
      state = state.copyWith(error: 'Failed to delete all downloads');
    }
  }

  /// Check if a track is downloaded.
  bool isDownloaded(int trackId) {
    return state.completed.any((d) => d.trackId == trackId);
  }

  /// Check if a track is currently downloading.
  bool isDownloading(int trackId) {
    return _service.isDownloading(trackId);
  }

  /// Get download progress for a track (0.0 to 1.0).
  double getProgress(int trackId) {
    final record = state.downloads.firstWhere(
      (d) => d.trackId == trackId,
      orElse: () => DownloadRecord(
        trackId: trackId,
        trackJson: '{}',
        filePath: '',
        quality: '',
        status: DownloadStatus.pending,
      ),
    );
    return record.progress;
  }

  /// Get local file path for a downloaded track.
  Future<String?> getLocalPath(int trackId) async {
    return _repository.getLocalPath(trackId);
  }

  /// Refresh downloads list.
  Future<void> refresh() async {
    state = state.copyWith(isLoading: true, clearError: true);
    await _loadDownloads();
  }

  @override
  void dispose() {
    _watchSubscription?.cancel();
    super.dispose();
  }
}

/// Downloads state provider.
final downloadsProvider =
    StateNotifierProvider<DownloadsNotifier, DownloadsState>((ref) {
  return DownloadsNotifier(
    repository: ref.watch(downloadsRepositoryProvider),
    service: ref.watch(downloadServiceProvider),
    ref: ref,
  );
});

/// Provider to check if a specific track is downloaded.
final isTrackDownloadedProvider = Provider.family<bool, int>((ref, trackId) {
  final downloads = ref.watch(downloadsProvider);
  return downloads.completed.any((d) => d.trackId == trackId);
});

/// Provider to get download status for a specific track.
final trackDownloadStatusProvider =
    Provider.family<DownloadStatus?, int>((ref, trackId) {
  final downloads = ref.watch(downloadsProvider);
  final record = downloads.downloads.cast<DownloadRecord?>().firstWhere(
        (d) => d?.trackId == trackId,
        orElse: () => null,
      );
  return record?.status;
});

/// Provider to get download progress for a specific track.
final trackDownloadProgressProvider =
    Provider.family<double, int>((ref, trackId) {
  final downloads = ref.watch(downloadsProvider);
  final record = downloads.downloads.cast<DownloadRecord?>().firstWhere(
        (d) => d?.trackId == trackId,
        orElse: () => null,
      );
  return record?.progress ?? 0.0;
});
```

**Step 2: Verify file syntax**

Run: `flutter analyze lib/features/downloads/presentation/downloads_providers.dart`
Expected: No issues found

---

## Task 7: Create Download Button Widget

**Files:**
- Create: `lib/features/downloads/presentation/widgets/download_button.dart`

**Step 1: Create widgets directory and button**

```dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:bitperfect/features/downloads/domain/download_status.dart';
import 'package:bitperfect/features/downloads/presentation/downloads_providers.dart';
import 'package:bitperfect/features/search/domain/track.dart';

/// A button that shows download status and allows downloading tracks.
class DownloadButton extends ConsumerWidget {
  const DownloadButton({
    super.key,
    required this.track,
    this.iconSize = 24,
    this.showLabel = false,
  });

  final Track track;
  final double iconSize;
  final bool showLabel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(trackDownloadStatusProvider(track.id));
    final progress = ref.watch(trackDownloadProgressProvider(track.id));
    final colorScheme = Theme.of(context).colorScheme;

    return Semantics(
      label: _getSemanticLabel(status),
      button: true,
      child: _buildButton(context, ref, status, progress, colorScheme),
    );
  }

  String _getSemanticLabel(DownloadStatus? status) {
    return switch (status) {
      DownloadStatus.completed => 'Downloaded. Tap to remove.',
      DownloadStatus.downloading => 'Downloading. Tap to cancel.',
      DownloadStatus.pending => 'Waiting to download. Tap to cancel.',
      DownloadStatus.failed => 'Download failed. Tap to retry.',
      DownloadStatus.paused => 'Download paused. Tap to resume.',
      DownloadStatus.cancelled || null => 'Download ${track.title}',
    };
  }

  Widget _buildButton(
    BuildContext context,
    WidgetRef ref,
    DownloadStatus? status,
    double progress,
    ColorScheme colorScheme,
  ) {
    if (showLabel) {
      return _buildLabeledButton(context, ref, status, progress, colorScheme);
    }

    return IconButton(
      icon: _buildIcon(status, progress, colorScheme),
      iconSize: iconSize,
      onPressed: () => _onPressed(context, ref, status),
      tooltip: _getTooltip(status),
    );
  }

  Widget _buildLabeledButton(
    BuildContext context,
    WidgetRef ref,
    DownloadStatus? status,
    double progress,
    ColorScheme colorScheme,
  ) {
    final label = _getLabel(status);
    final icon = _buildIcon(status, progress, colorScheme);

    if (status == DownloadStatus.downloading) {
      return TextButton.icon(
        onPressed: () => _onPressed(context, ref, status),
        icon: icon,
        label: Text('${(progress * 100).toInt()}%'),
      );
    }

    return TextButton.icon(
      onPressed: () => _onPressed(context, ref, status),
      icon: icon,
      label: Text(label),
    );
  }

  Widget _buildIcon(
    DownloadStatus? status,
    double progress,
    ColorScheme colorScheme,
  ) {
    return switch (status) {
      DownloadStatus.completed => Icon(
          Icons.download_done_rounded,
          color: colorScheme.primary,
        ),
      DownloadStatus.downloading => Stack(
          alignment: Alignment.center,
          children: [
            SizedBox(
              width: iconSize,
              height: iconSize,
              child: CircularProgressIndicator(
                value: progress,
                strokeWidth: 2,
                color: colorScheme.primary,
              ),
            ),
            Icon(
              Icons.close_rounded,
              size: iconSize * 0.6,
              color: colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      DownloadStatus.pending => Stack(
          alignment: Alignment.center,
          children: [
            SizedBox(
              width: iconSize,
              height: iconSize,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            Icon(
              Icons.close_rounded,
              size: iconSize * 0.6,
              color: colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      DownloadStatus.failed => Icon(
          Icons.error_outline_rounded,
          color: colorScheme.error,
        ),
      DownloadStatus.paused => const Icon(Icons.pause_circle_outline_rounded),
      DownloadStatus.cancelled || null => const Icon(
          Icons.download_rounded,
        ),
    };
  }

  String _getLabel(DownloadStatus? status) {
    return switch (status) {
      DownloadStatus.completed => 'Downloaded',
      DownloadStatus.downloading => 'Downloading',
      DownloadStatus.pending => 'Waiting',
      DownloadStatus.failed => 'Retry',
      DownloadStatus.paused => 'Paused',
      DownloadStatus.cancelled || null => 'Download',
    };
  }

  String _getTooltip(DownloadStatus? status) {
    return switch (status) {
      DownloadStatus.completed => 'Remove download',
      DownloadStatus.downloading => 'Cancel download',
      DownloadStatus.pending => 'Cancel download',
      DownloadStatus.failed => 'Retry download',
      DownloadStatus.paused => 'Resume download',
      DownloadStatus.cancelled || null => 'Download for offline',
    };
  }

  Future<void> _onPressed(
    BuildContext context,
    WidgetRef ref,
    DownloadStatus? status,
  ) async {
    HapticFeedback.lightImpact();
    final notifier = ref.read(downloadsProvider.notifier);
    final messenger = ScaffoldMessenger.of(context);

    switch (status) {
      case DownloadStatus.completed:
        // Confirm deletion
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Remove Download'),
            content: Text(
              'Remove "${track.title}" from downloads? '
              'You can download it again later.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Remove'),
              ),
            ],
          ),
        );
        if (confirmed == true) {
          await notifier.delete(track.id);
          if (context.mounted) {
            messenger.showSnackBar(
              const SnackBar(
                content: Text('Download removed'),
                behavior: SnackBarBehavior.floating,
              ),
            );
          }
        }

      case DownloadStatus.downloading:
      case DownloadStatus.pending:
        // Cancel download
        await notifier.cancel(track.id);
        if (context.mounted) {
          messenger.showSnackBar(
            const SnackBar(
              content: Text('Download cancelled'),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }

      case DownloadStatus.failed:
        // Retry download
        await notifier.retry(track.id);
        if (context.mounted) {
          messenger.showSnackBar(
            const SnackBar(
              content: Text('Retrying download...'),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }

      case DownloadStatus.paused:
        // Resume download
        await notifier.retry(track.id);

      case DownloadStatus.cancelled:
      case null:
        // Start new download
        final success = await notifier.download(track);
        if (context.mounted) {
          if (success) {
            messenger.showSnackBar(
              SnackBar(
                content: Text('Downloading "${track.title}"'),
                behavior: SnackBarBehavior.floating,
              ),
            );
          } else {
            messenger.showSnackBar(
              const SnackBar(
                content: Text('Failed to start download'),
                behavior: SnackBarBehavior.floating,
              ),
            );
          }
        }
    }
  }
}
```

**Step 2: Verify file syntax**

Run: `flutter analyze lib/features/downloads/presentation/widgets/download_button.dart`
Expected: No issues found

---

## Task 8: Create Downloads Page

**Files:**
- Create: `lib/features/downloads/presentation/downloads_page.dart`
- Reference: `lib/features/library/presentation/favorites_page.dart` (for list pattern)

**Step 1: Create the page**

```dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:bitperfect/core/constants/app_defaults.dart';
import 'package:bitperfect/core/utils/image_url_builder.dart';
import 'package:bitperfect/features/downloads/data/download_record.dart';
import 'package:bitperfect/features/downloads/domain/download_status.dart';
import 'package:bitperfect/features/downloads/presentation/downloads_providers.dart';
import 'package:bitperfect/features/player/presentation/audio_player_provider.dart';

/// Page displaying all downloads with management options.
class DownloadsPage extends ConsumerWidget {
  const DownloadsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(downloadsProvider);
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Downloads'),
        actions: [
          if (state.downloads.isNotEmpty)
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert),
              onSelected: (value) => _handleMenuAction(context, ref, value),
              itemBuilder: (context) => [
                const PopupMenuItem(
                  value: 'clear_completed',
                  child: Text('Clear completed'),
                ),
                const PopupMenuItem(
                  value: 'delete_all',
                  child: Text('Delete all'),
                ),
              ],
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.read(downloadsProvider.notifier).refresh(),
        child: _buildBody(context, ref, state, colorScheme, textTheme),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    WidgetRef ref,
    DownloadsState state,
    ColorScheme colorScheme,
    TextTheme textTheme,
  ) {
    if (state.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (state.error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, size: 48, color: colorScheme.error),
            const SizedBox(height: 16),
            Text(state.error!, style: textTheme.bodyLarge),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => ref.read(downloadsProvider.notifier).refresh(),
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    if (state.downloads.isEmpty) {
      return _buildEmptyState(colorScheme, textTheme);
    }

    return _buildDownloadsList(context, ref, state, colorScheme, textTheme);
  }

  Widget _buildEmptyState(ColorScheme colorScheme, TextTheme textTheme) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.download_rounded,
              size: 64,
              color: colorScheme.onSurfaceVariant.withOpacity(0.5),
            ),
            const SizedBox(height: 16),
            Text(
              'No downloads yet',
              style: textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              'Tap the download button on any track to save it for offline listening.',
              style: textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDownloadsList(
    BuildContext context,
    WidgetRef ref,
    DownloadsState state,
    ColorScheme colorScheme,
    TextTheme textTheme,
  ) {
    final inProgress = state.inProgress;
    final completed = state.completed;
    final failed = state.failed;

    return CustomScrollView(
      slivers: [
        // Storage info header
        SliverToBoxAdapter(
          child: _buildStorageInfo(state, colorScheme, textTheme),
        ),

        // In Progress section
        if (inProgress.isNotEmpty) ...[
          SliverToBoxAdapter(
            child: _buildSectionHeader('Downloading', textTheme),
          ),
          SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) =>
                  _buildDownloadTile(context, ref, inProgress[index]),
              childCount: inProgress.length,
            ),
          ),
        ],

        // Failed section
        if (failed.isNotEmpty) ...[
          SliverToBoxAdapter(
            child: _buildSectionHeader('Failed', textTheme),
          ),
          SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) =>
                  _buildDownloadTile(context, ref, failed[index]),
              childCount: failed.length,
            ),
          ),
        ],

        // Completed section
        if (completed.isNotEmpty) ...[
          SliverToBoxAdapter(
            child: _buildSectionHeader(
              'Downloaded (${_formatSize(state.totalSize)})',
              textTheme,
            ),
          ),
          SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) =>
                  _buildDownloadTile(context, ref, completed[index]),
              childCount: completed.length,
            ),
          ),
        ],

        // Bottom padding for mini player
        const SliverToBoxAdapter(
          child: SizedBox(height: AppDefaults.miniPlayerHeight + 16),
        ),
      ],
    );
  }

  Widget _buildStorageInfo(
    DownloadsState state,
    ColorScheme colorScheme,
    TextTheme textTheme,
  ) {
    final completedCount = state.completed.length;
    final totalSize = _formatSize(state.totalSize);

    return Container(
      padding: const EdgeInsets.all(16),
      margin: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(
            Icons.folder_rounded,
            color: colorScheme.primary,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$completedCount tracks downloaded',
                  style: textTheme.titleSmall,
                ),
                Text(
                  'Using $totalSize',
                  style: textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title, TextTheme textTheme) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Text(
        title,
        style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
      ),
    );
  }

  Widget _buildDownloadTile(
    BuildContext context,
    WidgetRef ref,
    DownloadRecord record,
  ) {
    final track = record.track;
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Dismissible(
      key: ValueKey(record.trackId),
      direction: DismissDirection.endToStart,
      background: Container(
        color: colorScheme.error,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 16),
        child: const Icon(Icons.delete, color: Colors.white),
      ),
      confirmDismiss: (_) => _confirmDelete(context, track.title),
      onDismissed: (_) {
        ref.read(downloadsProvider.notifier).delete(record.trackId);
      },
      child: ListTile(
        leading: _buildLeading(record, colorScheme),
        title: Text(
          track.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: _buildSubtitle(record, colorScheme, textTheme),
        trailing: _buildTrailing(context, ref, record, colorScheme),
        onTap: record.status == DownloadStatus.completed
            ? () => _playDownloaded(context, ref, record)
            : null,
      ),
    );
  }

  Widget _buildLeading(DownloadRecord record, ColorScheme colorScheme) {
    final coverUrl = record.track.coverArtId != null
        ? ImageUrlBuilder.album(record.track.coverArtId!, size: 160)
        : null;

    return Stack(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: coverUrl != null
              ? Image.network(
                  coverUrl,
                  width: 48,
                  height: 48,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    width: 48,
                    height: 48,
                    color: colorScheme.surfaceContainerHighest,
                    child: const Icon(Icons.music_note),
                  ),
                )
              : Container(
                  width: 48,
                  height: 48,
                  color: colorScheme.surfaceContainerHighest,
                  child: const Icon(Icons.music_note),
                ),
        ),
        if (record.status == DownloadStatus.downloading)
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                color: Colors.black54,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Center(
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    value: record.progress,
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
        if (record.status == DownloadStatus.completed)
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                color: colorScheme.primary,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Icon(
                Icons.download_done,
                size: 12,
                color: colorScheme.onPrimary,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildSubtitle(
    DownloadRecord record,
    ColorScheme colorScheme,
    TextTheme textTheme,
  ) {
    final track = record.track;

    String subtitle = track.primaryArtist;
    if (record.status == DownloadStatus.downloading) {
      final percent = (record.progress * 100).toInt();
      final downloaded = _formatSize(record.downloadedBytes);
      final total = _formatSize(record.fileSize);
      subtitle = '$percent% - $downloaded / $total';
    } else if (record.status == DownloadStatus.pending) {
      subtitle = 'Waiting...';
    } else if (record.status == DownloadStatus.failed) {
      subtitle = record.errorMessage ?? 'Download failed';
    } else if (record.status == DownloadStatus.completed) {
      subtitle = '${track.primaryArtist} - ${_formatSize(record.fileSize)}';
    }

    return Text(
      subtitle,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: textTheme.bodySmall?.copyWith(
        color: record.status == DownloadStatus.failed
            ? colorScheme.error
            : colorScheme.onSurfaceVariant,
      ),
    );
  }

  Widget _buildTrailing(
    BuildContext context,
    WidgetRef ref,
    DownloadRecord record,
    ColorScheme colorScheme,
  ) {
    final notifier = ref.read(downloadsProvider.notifier);

    return switch (record.status) {
      DownloadStatus.downloading || DownloadStatus.pending => IconButton(
          icon: const Icon(Icons.close),
          onPressed: () {
            HapticFeedback.lightImpact();
            notifier.cancel(record.trackId);
          },
          tooltip: 'Cancel',
        ),
      DownloadStatus.failed => IconButton(
          icon: Icon(Icons.refresh, color: colorScheme.primary),
          onPressed: () {
            HapticFeedback.lightImpact();
            notifier.retry(record.trackId);
          },
          tooltip: 'Retry',
        ),
      DownloadStatus.completed => IconButton(
          icon: const Icon(Icons.play_arrow),
          onPressed: () => _playDownloaded(context, ref, record),
          tooltip: 'Play',
        ),
      _ => const SizedBox.shrink(),
    };
  }

  Future<bool> _confirmDelete(BuildContext context, String title) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Download'),
        content: Text('Remove "$title" from downloads?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  Future<void> _playDownloaded(
    BuildContext context,
    WidgetRef ref,
    DownloadRecord record,
  ) async {
    HapticFeedback.lightImpact();
    final playerNotifier = ref.read(playerStateProvider.notifier);
    await playerNotifier.play(record.track);
    if (context.mounted) {
      context.push('/now-playing');
    }
  }

  void _handleMenuAction(
    BuildContext context,
    WidgetRef ref,
    String action,
  ) async {
    final notifier = ref.read(downloadsProvider.notifier);

    switch (action) {
      case 'clear_completed':
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Clear Completed'),
            content: const Text(
              'Remove all completed downloads? The files will be deleted.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Clear'),
              ),
            ],
          ),
        );
        if (confirmed == true) {
          final state = ref.read(downloadsProvider);
          for (final record in state.completed) {
            await notifier.delete(record.trackId);
          }
        }

      case 'delete_all':
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Delete All Downloads'),
            content: const Text(
              'Are you sure you want to delete all downloads? '
              'This action cannot be undone.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.error,
                ),
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Delete All'),
              ),
            ],
          ),
        );
        if (confirmed == true) {
          await notifier.deleteAll();
        }
    }
  }

  String _formatSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }
}
```

**Step 2: Verify file syntax**

Run: `flutter analyze lib/features/downloads/presentation/downloads_page.dart`
Expected: No issues found

---

## Task 9: Add Downloads Route

**Files:**
- Modify: `lib/core/router/app_router.dart`

**Step 1: Add import**

Add after line 17 (`import 'package:bitperfect/features/playlists/presentation/playlist_detail_page.dart';`):

```dart
import 'package:bitperfect/features/downloads/presentation/downloads_page.dart';
```

**Step 2: Add downloads route**

Add after the `/history` route (after line 101):

```dart
          // -- Downloads ------------------------------------------------------
          GoRoute(
            path: '/downloads',
            name: 'downloads',
            builder: (context, state) => const DownloadsPage(),
          ),
```

**Step 3: Update nav item mapping**

In `_currentIndex()` method, add mapping for downloads to Settings tab. Update the comment block around line 285-296 to include:

```dart
    // /downloads -> Settings (index 4) - accessed from settings
```

And update the condition:

```dart
    if (path == '/history' || path == '/stats' || path == '/downloads') {
      return 4; // Settings
    }
```

**Step 4: Verify file syntax**

Run: `flutter analyze lib/core/router/app_router.dart`
Expected: No issues found

---

## Task 10: Add Downloads Entry in Settings

**Files:**
- Modify: `lib/features/settings/presentation/settings_page.dart`

**Step 1: Find the settings list and add downloads tile**

Add a new ListTile for Downloads in the appropriate section (near History and Stats):

```dart
            ListTile(
              leading: const Icon(Icons.download_rounded),
              title: const Text('Downloads'),
              subtitle: const Text('Manage offline tracks'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/downloads'),
            ),
```

**Step 2: Verify file syntax**

Run: `flutter analyze lib/features/settings/presentation/settings_page.dart`
Expected: No issues found

---

## Task 11: Integrate Download Button into TrackTile

**Files:**
- Modify: `lib/features/search/presentation/widgets/track_tile.dart`

**Step 1: Add import**

```dart
import 'package:bitperfect/features/downloads/presentation/widgets/download_button.dart';
```

**Step 2: Add download button to track actions**

Find the trailing actions area and add the DownloadButton. The exact location depends on the current TrackTile implementation, but typically in the trailing widget or popup menu.

**Step 3: Verify file syntax**

Run: `flutter analyze lib/features/search/presentation/widgets/track_tile.dart`
Expected: No issues found

---

## Task 12: Integrate Player with Downloads

**Files:**
- Modify: `lib/features/player/presentation/audio_player_provider.dart`

**Step 1: Add imports**

```dart
import 'package:bitperfect/features/downloads/presentation/downloads_providers.dart';
```

**Step 2: Update PlayerNotifier to check for local files**

In the `play()` method, before resolving stream URL, check if track is downloaded:

```dart
// Check for downloaded file first
final downloadsNotifier = _ref.read(downloadsProvider.notifier);
final localPath = await downloadsNotifier.getLocalPath(track.id);
if (localPath != null) {
  debugPrint('[BitPerfect] Playing from local file: $localPath');
  await _player.setFilePath(localPath);
  _player.play();
  return;
}
// Fall back to streaming
```

**Step 3: Verify file syntax**

Run: `flutter analyze lib/features/player/presentation/audio_player_provider.dart`
Expected: No issues found

---

## Task 13: Add Download Option to Context Menus

**Files:**
- Modify: `lib/features/album/presentation/album_detail_page.dart` (album track list)
- Modify: `lib/features/playlists/presentation/playlist_detail_page.dart` (playlist tracks)

**Step 1: Add download option to track context menus**

In each popup menu for tracks, add:

```dart
PopupMenuItem(
  child: const ListTile(
    leading: Icon(Icons.download_rounded),
    title: Text('Download'),
    contentPadding: EdgeInsets.zero,
  ),
  onTap: () {
    final notifier = ref.read(downloadsProvider.notifier);
    notifier.download(track);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Downloading "${track.title}"'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  },
),
```

**Step 2: Verify file syntax**

Run: `flutter analyze lib/features/album/presentation/album_detail_page.dart`
Run: `flutter analyze lib/features/playlists/presentation/playlist_detail_page.dart`
Expected: No issues found

---

## Task 14: Write Unit Tests

**Files:**
- Create: `test/features/downloads/downloads_repository_test.dart`
- Create: `test/features/downloads/download_service_test.dart`

**Step 1: Create repository tests**

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'package:bitperfect/features/downloads/data/download_record.dart';
import 'package:bitperfect/features/downloads/data/downloads_repository.dart';
import 'package:bitperfect/features/downloads/domain/download_status.dart';

void main() {
  late DownloadsRepository repository;

  setUpAll(() async {
    // Initialize Hive for testing
    Hive.init('./test_hive');
    Hive.registerAdapter(DownloadRecordAdapter());
  });

  setUp(() async {
    repository = DownloadsRepository();
    await repository.init();
  });

  tearDown(() async {
    await Hive.deleteBoxFromDisk('downloads');
  });

  group('DownloadsRepository', () {
    test('should add and retrieve download record', () async {
      final record = DownloadRecord(
        trackId: 123,
        trackJson: '{"id":123,"title":"Test"}',
        filePath: '/test/path.mp3',
        quality: 'HIGH',
        status: DownloadStatus.pending,
      );

      await repository.add(record);
      final retrieved = await repository.getByTrackId(123);

      expect(retrieved, isNotNull);
      expect(retrieved!.trackId, equals(123));
      expect(retrieved.status, equals(DownloadStatus.pending));
    });

    test('should return null for non-existent track', () async {
      final retrieved = await repository.getByTrackId(999);
      expect(retrieved, isNull);
    });

    test('should update download record', () async {
      final record = DownloadRecord(
        trackId: 123,
        trackJson: '{"id":123,"title":"Test"}',
        filePath: '/test/path.mp3',
        quality: 'HIGH',
        status: DownloadStatus.pending,
      );

      await repository.add(record);
      final updated = record.copyWith(status: DownloadStatus.completed);
      await repository.update(updated);

      final retrieved = await repository.getByTrackId(123);
      expect(retrieved!.status, equals(DownloadStatus.completed));
    });

    test('should delete download record', () async {
      final record = DownloadRecord(
        trackId: 123,
        trackJson: '{"id":123,"title":"Test"}',
        filePath: '/test/path.mp3',
        quality: 'HIGH',
        status: DownloadStatus.completed,
      );

      await repository.add(record);
      await repository.delete(123);

      final retrieved = await repository.getByTrackId(123);
      expect(retrieved, isNull);
    });
  });
}
```

**Step 2: Run tests**

Run: `flutter test test/features/downloads/`
Expected: All tests pass

---

## Task 15: Run Full Verification

**Step 1: Run static analysis**

```bash
flutter analyze lib/
```

Expected: No issues found

**Step 2: Run all tests**

```bash
flutter test
```

Expected: All tests pass

**Step 3: Build app**

```bash
flutter build apk --debug
```

Expected: Build succeeds

---

## Task 16: Commit

```bash
git add lib/features/downloads/ lib/main.dart lib/core/router/app_router.dart lib/features/settings/presentation/settings_page.dart lib/features/search/presentation/widgets/track_tile.dart lib/features/player/presentation/audio_player_provider.dart lib/features/album/presentation/album_detail_page.dart lib/features/playlists/presentation/playlist_detail_page.dart test/features/downloads/
git commit -m "feat: add download tracks for offline playback

- Add downloads feature with Hive persistence
- DownloadService with Dio progress tracking
- Downloads page with management UI
- Download button widget for tracks
- Player integration to play from local files
- Context menu download options in albums/playlists"
```

---

## Summary

### New Files Created
```
lib/features/downloads/
├── data/
│   ├── download_record.dart         # Model + TypeAdapter (typeId: 20)
│   ├── download_service.dart        # Dio-based downloader
│   └── downloads_repository.dart    # Hive storage
├── domain/
│   └── download_status.dart         # Status enum
└── presentation/
    ├── downloads_page.dart          # Management UI
    ├── downloads_providers.dart     # Riverpod state
    └── widgets/
        └── download_button.dart     # Reusable button

test/features/downloads/
├── downloads_repository_test.dart
└── download_service_test.dart
```

### Files Modified
- `lib/main.dart` - Register DownloadRecordAdapter
- `lib/core/router/app_router.dart` - Add /downloads route
- `lib/features/settings/presentation/settings_page.dart` - Add downloads entry
- `lib/features/search/presentation/widgets/track_tile.dart` - Add download button
- `lib/features/player/presentation/audio_player_provider.dart` - Check local files
- `lib/features/album/presentation/album_detail_page.dart` - Context menu option
- `lib/features/playlists/presentation/playlist_detail_page.dart` - Context menu option

### Key Features
1. Download tracks with progress tracking
2. Queue multiple downloads
3. Pause/cancel/retry downloads
4. Manage downloads from dedicated page
5. Automatic playback from local files when available
6. Storage usage display
7. Swipe to delete downloads
