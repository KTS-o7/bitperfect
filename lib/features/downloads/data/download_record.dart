import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'package:bitperfect/features/downloads/domain/download_status.dart';
import 'package:bitperfect/features/search/domain/track.dart';

/// A record representing a downloaded track stored in Hive.
///
/// Tracks are stored with their full metadata serialized as JSON to allow
/// offline playback without needing to fetch track details from the API.
/// The trackId is used as the Hive key for efficient lookups.
class DownloadRecord extends HiveObject {
  DownloadRecord({
    required this.trackId,
    required this.trackJson,
    required this.filePath,
    required this.quality,
    required this.status,
    required this.progress,
    required this.fileSize,
    required this.downloadedBytes,
    this.errorMessage,
    required this.createdAt,
    this.completedAt,
  });

  /// Cached decoded track to avoid re-parsing JSON on every access.
  Track? _cachedTrack;

  /// Track ID, used as Hive key for efficient lookups.
  final int trackId;

  /// Track metadata serialized as JSON for offline access.
  final String trackJson;

  /// Local file path where the audio file is stored.
  final String filePath;

  /// Quality tier used for this download (e.g. 'LOSSLESS', 'HI_RES_LOSSLESS').
  final String quality;

  /// Current download status.
  final DownloadStatus status;

  /// Download progress from 0.0 to 1.0.
  final double progress;

  /// Total file size in bytes (0 if unknown).
  final int fileSize;

  /// Number of bytes downloaded so far.
  final int downloadedBytes;

  /// Error message if the download failed.
  final String? errorMessage;

  /// When this download was queued.
  final DateTime createdAt;

  /// When the download completed (null if not yet completed).
  final DateTime? completedAt;

  // ---------------------------------------------------------------------------
  // Computed helpers
  // ---------------------------------------------------------------------------

  /// Deserializes the track metadata from JSON.
  ///
  /// Returns the full [Track] object for UI display and playback.
  /// The result is cached to avoid re-parsing JSON on every access.
  ///
  /// If the JSON is corrupted or invalid, returns a placeholder track
  /// with the known trackId to allow graceful degradation.
  Track get track {
    if (_cachedTrack != null) return _cachedTrack!;
    try {
      final json = jsonDecode(trackJson) as Map<String, dynamic>;
      _cachedTrack = Track.fromJson(json);
    } catch (e) {
      debugPrint('[BitPerfect] Failed to decode track JSON for $trackId: $e');
      // Return a placeholder track with known ID for graceful degradation
      _cachedTrack = Track(
        id: trackId,
        title: 'Unknown Track',
        duration: 0,
        artists: const [],
      );
    }
    return _cachedTrack!;
  }

  /// Whether this download is currently active (pending or downloading).
  bool get isActive =>
      status == DownloadStatus.pending || status == DownloadStatus.downloading;

  /// Whether this download can be resumed.
  bool get canResume =>
      status == DownloadStatus.paused || status == DownloadStatus.failed;

  /// Human-readable file size (e.g. "12.5 MB").
  String get formattedFileSize {
    if (fileSize == 0) return 'Unknown size';
    if (fileSize < 1024) return '$fileSize B';
    if (fileSize < 1024 * 1024) {
      return '${(fileSize / 1024).toStringAsFixed(1)} KB';
    }
    return '${(fileSize / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  // ---------------------------------------------------------------------------
  // Factory constructors
  // ---------------------------------------------------------------------------

  /// Creates a new download record from a track.
  ///
  /// Initializes the record in [DownloadStatus.pending] state with zero progress.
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
      progress: 0.0,
      fileSize: 0,
      downloadedBytes: 0,
      createdAt: DateTime.now(),
    );
  }

  // ---------------------------------------------------------------------------
  // copyWith
  // ---------------------------------------------------------------------------

  /// Creates a copy of this record with the given fields replaced.
  ///
  /// Set [clearErrorMessage] to true to clear the error message to null.
  DownloadRecord copyWith({
    int? trackId,
    String? trackJson,
    String? filePath,
    String? quality,
    DownloadStatus? status,
    double? progress,
    int? fileSize,
    int? downloadedBytes,
    String? errorMessage,
    bool clearErrorMessage = false,
    DateTime? createdAt,
    DateTime? completedAt,
  }) {
    return DownloadRecord(
      trackId: trackId ?? this.trackId,
      trackJson: trackJson ?? this.trackJson,
      filePath: filePath ?? this.filePath,
      quality: quality ?? this.quality,
      status: status ?? this.status,
      progress: progress ?? this.progress,
      fileSize: fileSize ?? this.fileSize,
      downloadedBytes: downloadedBytes ?? this.downloadedBytes,
      errorMessage: clearErrorMessage
          ? null
          : (errorMessage ?? this.errorMessage),
      createdAt: createdAt ?? this.createdAt,
      completedAt: completedAt ?? this.completedAt,
    );
  }

  // ---------------------------------------------------------------------------
  // Equality & debugging
  // ---------------------------------------------------------------------------

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DownloadRecord &&
          runtimeType == other.runtimeType &&
          trackId == other.trackId;

  @override
  int get hashCode => trackId.hashCode;

  @override
  String toString() =>
      'DownloadRecord(trackId: $trackId, status: $status, progress: ${(progress * 100).toStringAsFixed(1)}%)';
}

// =============================================================================
// Hive Type Adapters
// =============================================================================

/// Hive type adapter for [DownloadStatus] enum.
///
/// Type ID: 21
class DownloadStatusAdapter extends TypeAdapter<DownloadStatus> {
  @override
  final int typeId = 21;

  @override
  DownloadStatus read(BinaryReader reader) {
    final index = reader.readByte();
    // Bounds check to handle data corruption or enum changes
    if (index < 0 || index >= DownloadStatus.values.length) {
      return DownloadStatus.failed; // Safe fallback
    }
    return DownloadStatus.values[index];
  }

  @override
  void write(BinaryWriter writer, DownloadStatus obj) {
    writer.writeByte(obj.index);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DownloadStatusAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}

/// Hive type adapter for [DownloadRecord].
///
/// Type ID: 20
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
      status: fields[4] as DownloadStatus,
      progress: fields[5] as double,
      fileSize: fields[6] as int,
      downloadedBytes: fields[7] as int,
      errorMessage: fields[8] as String?,
      createdAt: fields[9] as DateTime,
      completedAt: fields[10] as DateTime?,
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
      ..write(obj.status)
      ..writeByte(5)
      ..write(obj.progress)
      ..writeByte(6)
      ..write(obj.fileSize)
      ..writeByte(7)
      ..write(obj.downloadedBytes)
      ..writeByte(8)
      ..write(obj.errorMessage)
      ..writeByte(9)
      ..write(obj.createdAt)
      ..writeByte(10)
      ..write(obj.completedAt);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DownloadRecordAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
