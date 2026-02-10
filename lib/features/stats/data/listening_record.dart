import 'package:hive_flutter/hive_flutter.dart';

/// A single listening record capturing one track play session.
///
/// Stored in Hive for permanent retention to power listening statistics.
/// Unlike the play history (capped at 200 entries), this stores all plays
/// indefinitely for accurate aggregations.
class ListeningRecord extends HiveObject {
  ListeningRecord({
    required this.trackId,
    required this.trackTitle,
    required this.artistId,
    required this.artistName,
    this.albumId,
    this.albumTitle,
    required this.durationSeconds,
    required this.listenedSeconds,
    required this.completedFully,
    required this.timestamp,
  });

  /// Unique track identifier.
  final int trackId;

  /// Track title for display without re-fetching.
  final String trackTitle;

  /// Primary artist's ID.
  final int artistId;

  /// Primary artist's name for display.
  final String artistName;

  /// Album ID, if available.
  final int? albumId;

  /// Album title, if available.
  final String? albumTitle;

  /// Track's full duration in seconds.
  final int durationSeconds;

  /// How many seconds the user actually listened to.
  final int listenedSeconds;

  /// Whether the track was completed (listened >= 90% of duration).
  final bool completedFully;

  /// When this listening session occurred.
  final DateTime timestamp;

  /// Completion threshold: 90% of track duration.
  static const double completionThreshold = 0.9;

  /// Creates a record from track data and listening duration.
  factory ListeningRecord.fromPlaySession({
    required int trackId,
    required String trackTitle,
    required int artistId,
    required String artistName,
    int? albumId,
    String? albumTitle,
    required int durationSeconds,
    required int listenedSeconds,
  }) {
    final completedFully =
        listenedSeconds >= (durationSeconds * completionThreshold);

    return ListeningRecord(
      trackId: trackId,
      trackTitle: trackTitle,
      artistId: artistId,
      artistName: artistName,
      albumId: albumId,
      albumTitle: albumTitle,
      durationSeconds: durationSeconds,
      listenedSeconds: listenedSeconds,
      completedFully: completedFully,
      timestamp: DateTime.now(),
    );
  }

  @override
  String toString() =>
      'ListeningRecord(track: $trackTitle, listened: ${listenedSeconds}s, '
      'completed: $completedFully)';
}

/// Hive type adapter for [ListeningRecord].
///
/// Type ID: 10
class ListeningRecordAdapter extends TypeAdapter<ListeningRecord> {
  @override
  final int typeId = 10;

  @override
  ListeningRecord read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return ListeningRecord(
      trackId: fields[0] as int,
      trackTitle: fields[1] as String,
      artistId: fields[2] as int,
      artistName: fields[3] as String,
      albumId: fields[4] as int?,
      albumTitle: fields[5] as String?,
      durationSeconds: fields[6] as int,
      listenedSeconds: fields[7] as int,
      completedFully: fields[8] as bool,
      timestamp: fields[9] as DateTime,
    );
  }

  @override
  void write(BinaryWriter writer, ListeningRecord obj) {
    writer
      ..writeByte(10) // number of fields
      ..writeByte(0)
      ..write(obj.trackId)
      ..writeByte(1)
      ..write(obj.trackTitle)
      ..writeByte(2)
      ..write(obj.artistId)
      ..writeByte(3)
      ..write(obj.artistName)
      ..writeByte(4)
      ..write(obj.albumId)
      ..writeByte(5)
      ..write(obj.albumTitle)
      ..writeByte(6)
      ..write(obj.durationSeconds)
      ..writeByte(7)
      ..write(obj.listenedSeconds)
      ..writeByte(8)
      ..write(obj.completedFully)
      ..writeByte(9)
      ..write(obj.timestamp);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ListeningRecordAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}

// =============================================================================
// Aggregated Day Stats - for data retention/compression
// =============================================================================

/// Aggregated statistics for a single day.
///
/// When detailed [ListeningRecord]s are older than the retention period,
/// they are compressed into this summary format to save storage while
/// preserving key statistics for lifetime aggregations.
class AggregatedDayStats extends HiveObject {
  AggregatedDayStats({
    required this.date,
    required this.totalListenedSeconds,
    required this.tracksPlayed,
    required this.tracksCompleted,
    required this.topArtistId,
    required this.topArtistName,
    required this.topArtistPlayCount,
    required this.topTrackId,
    required this.topTrackTitle,
    required this.topTrackPlayCount,
    this.topAlbumId,
    this.topAlbumTitle,
    this.topAlbumPlayCount,
  });

  /// The date this summary represents (time portion zeroed).
  final DateTime date;

  /// Total seconds listened on this day.
  final int totalListenedSeconds;

  /// Number of tracks played (including partial plays).
  final int tracksPlayed;

  /// Number of tracks completed (>= 90% listened).
  final int tracksCompleted;

  /// Most-played artist's ID on this day.
  final int topArtistId;

  /// Most-played artist's name.
  final String topArtistName;

  /// Number of plays for the top artist.
  final int topArtistPlayCount;

  /// Most-played track's ID on this day.
  final int topTrackId;

  /// Most-played track's title.
  final String topTrackTitle;

  /// Number of plays for the top track.
  final int topTrackPlayCount;

  /// Most-played album's ID (if available).
  final int? topAlbumId;

  /// Most-played album's title (if available).
  final String? topAlbumTitle;

  /// Number of plays for the top album.
  final int? topAlbumPlayCount;

  /// Creates an aggregated summary from a list of records for a single day.
  factory AggregatedDayStats.fromRecords(
    DateTime date,
    List<ListeningRecord> records,
  ) {
    if (records.isEmpty) {
      throw ArgumentError('Cannot aggregate empty record list');
    }

    // Aggregate totals
    int totalListened = 0;
    int completed = 0;
    final artistCounts = <int, _ArtistCount>{};
    final trackCounts = <int, _TrackCount>{};
    final albumCounts = <int, _AlbumCount>{};

    for (final record in records) {
      totalListened += record.listenedSeconds;
      if (record.completedFully) completed++;

      // Count by artist
      artistCounts.update(
        record.artistId,
        (existing) => existing..count += 1,
        ifAbsent: () => _ArtistCount(record.artistName, 1),
      );

      // Count by track
      trackCounts.update(
        record.trackId,
        (existing) => existing..count += 1,
        ifAbsent: () => _TrackCount(record.trackTitle, 1),
      );

      // Count by album
      if (record.albumId != null) {
        albumCounts.update(
          record.albumId!,
          (existing) => existing..count += 1,
          ifAbsent: () => _AlbumCount(record.albumTitle ?? '', 1),
        );
      }
    }

    // Find top artist
    final topArtist = artistCounts.entries.reduce(
      (a, b) => a.value.count > b.value.count ? a : b,
    );

    // Find top track
    final topTrack = trackCounts.entries.reduce(
      (a, b) => a.value.count > b.value.count ? a : b,
    );

    // Find top album (if any)
    int? topAlbumId;
    String? topAlbumTitle;
    int? topAlbumPlayCount;
    if (albumCounts.isNotEmpty) {
      final topAlbum = albumCounts.entries.reduce(
        (a, b) => a.value.count > b.value.count ? a : b,
      );
      topAlbumId = topAlbum.key;
      topAlbumTitle = topAlbum.value.title;
      topAlbumPlayCount = topAlbum.value.count;
    }

    return AggregatedDayStats(
      date: DateTime(date.year, date.month, date.day),
      totalListenedSeconds: totalListened,
      tracksPlayed: records.length,
      tracksCompleted: completed,
      topArtistId: topArtist.key,
      topArtistName: topArtist.value.name,
      topArtistPlayCount: topArtist.value.count,
      topTrackId: topTrack.key,
      topTrackTitle: topTrack.value.title,
      topTrackPlayCount: topTrack.value.count,
      topAlbumId: topAlbumId,
      topAlbumTitle: topAlbumTitle,
      topAlbumPlayCount: topAlbumPlayCount,
    );
  }

  @override
  String toString() =>
      'AggregatedDayStats(date: $date, listened: ${totalListenedSeconds}s, '
      'tracks: $tracksPlayed)';
}

// Helper classes for counting
class _ArtistCount {
  _ArtistCount(this.name, this.count);
  final String name;
  int count;
}

class _TrackCount {
  _TrackCount(this.title, this.count);
  final String title;
  int count;
}

class _AlbumCount {
  _AlbumCount(this.title, this.count);
  final String title;
  int count;
}

/// Hive type adapter for [AggregatedDayStats].
///
/// Type ID: 11
class AggregatedDayStatsAdapter extends TypeAdapter<AggregatedDayStats> {
  @override
  final int typeId = 11;

  @override
  AggregatedDayStats read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return AggregatedDayStats(
      date: fields[0] as DateTime,
      totalListenedSeconds: fields[1] as int,
      tracksPlayed: fields[2] as int,
      tracksCompleted: fields[3] as int,
      topArtistId: fields[4] as int,
      topArtistName: fields[5] as String,
      topArtistPlayCount: fields[6] as int,
      topTrackId: fields[7] as int,
      topTrackTitle: fields[8] as String,
      topTrackPlayCount: fields[9] as int,
      topAlbumId: fields[10] as int?,
      topAlbumTitle: fields[11] as String?,
      topAlbumPlayCount: fields[12] as int?,
    );
  }

  @override
  void write(BinaryWriter writer, AggregatedDayStats obj) {
    writer
      ..writeByte(13) // number of fields
      ..writeByte(0)
      ..write(obj.date)
      ..writeByte(1)
      ..write(obj.totalListenedSeconds)
      ..writeByte(2)
      ..write(obj.tracksPlayed)
      ..writeByte(3)
      ..write(obj.tracksCompleted)
      ..writeByte(4)
      ..write(obj.topArtistId)
      ..writeByte(5)
      ..write(obj.topArtistName)
      ..writeByte(6)
      ..write(obj.topArtistPlayCount)
      ..writeByte(7)
      ..write(obj.topTrackId)
      ..writeByte(8)
      ..write(obj.topTrackTitle)
      ..writeByte(9)
      ..write(obj.topTrackPlayCount)
      ..writeByte(10)
      ..write(obj.topAlbumId)
      ..writeByte(11)
      ..write(obj.topAlbumTitle)
      ..writeByte(12)
      ..write(obj.topAlbumPlayCount);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AggregatedDayStatsAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
