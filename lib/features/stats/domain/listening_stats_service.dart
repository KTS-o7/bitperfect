import 'package:bitperfect/features/stats/data/listening_record.dart';
import 'package:bitperfect/features/stats/data/listening_stats_repository.dart';
import 'package:bitperfect/features/stats/domain/listening_stats.dart';

/// Service for computing aggregated listening statistics from raw records.
class ListeningStatsService {
  ListeningStatsService(this._repository);

  final ListeningStatsRepository _repository;

  /// Cached stats result.
  ListeningStats? _cachedStats;

  /// When the cache was last updated.
  DateTime? _cacheTime;

  /// Cache duration before stats need to be recomputed.
  static const _cacheDuration = Duration(minutes: 5);

  /// Invalidates the cache, forcing recomputation on next access.
  void invalidateCache() {
    _cachedStats = null;
    _cacheTime = null;
  }

  /// Computes and returns the overall listening statistics.
  ///
  /// Results are cached for [_cacheDuration] to avoid expensive recomputation.
  Future<ListeningStats> getOverallStats({int topLimit = 10}) async {
    // Return cached if valid
    if (_cachedStats != null &&
        _cacheTime != null &&
        DateTime.now().difference(_cacheTime!) < _cacheDuration) {
      return _cachedStats!;
    }

    final records = await _repository.getAll();
    if (records.isEmpty) {
      _cachedStats = ListeningStats.empty;
      _cacheTime = DateTime.now();
      return _cachedStats!;
    }

    // Compute totals
    var totalListeningTime = Duration.zero;
    var totalCompletedTracks = 0;

    for (final record in records) {
      totalListeningTime += Duration(seconds: record.listenedSeconds);
      if (record.completedFully) totalCompletedTracks++;
    }

    // Compute top items
    final topArtists = _computeTopArtists(records, topLimit);
    final topTracks = _computeTopTracks(records, topLimit);
    final topAlbums = _computeTopAlbums(records, topLimit);

    // Compute streaks
    final streakData = await _computeStreaks();

    // Compute time distributions
    final weekdayDist = _computeWeekdayDistribution(records);
    final hourlyDist = _computeHourlyDistribution(records);

    // Compute period comparisons
    final now = DateTime.now();
    final thisWeekStart = _getStartOfWeek(now);
    final lastWeekStart = thisWeekStart.subtract(const Duration(days: 7));
    final thisMonthStart = DateTime(now.year, now.month, 1);
    final lastMonthStart = DateTime(now.year, now.month - 1, 1);

    final thisWeekTime = _getListeningTimeInRange(records, thisWeekStart, now);
    final lastWeekTime = _getListeningTimeInRange(
      records,
      lastWeekStart,
      thisWeekStart,
    );
    final thisMonthTime = _getListeningTimeInRange(
      records,
      thisMonthStart,
      now,
    );
    final lastMonthTime = _getListeningTimeInRange(
      records,
      lastMonthStart,
      thisMonthStart,
    );

    _cachedStats = ListeningStats(
      totalListeningTime: totalListeningTime,
      totalTracksPlayed: records.length,
      totalCompletedTracks: totalCompletedTracks,
      topArtists: topArtists,
      topTracks: topTracks,
      topAlbums: topAlbums,
      currentStreakDays: streakData.$1,
      currentStreakStart: streakData.$2,
      longestStreakDays: streakData.$3,
      weekdayDistribution: weekdayDist,
      hourlyDistribution: hourlyDist,
      thisWeekTime: thisWeekTime,
      lastWeekTime: lastWeekTime,
      thisMonthTime: thisMonthTime,
      lastMonthTime: lastMonthTime,
    );
    _cacheTime = DateTime.now();

    return _cachedStats!;
  }

  /// Returns the top artists by play count.
  List<ArtistStat> _computeTopArtists(
    List<ListeningRecord> records,
    int limit,
  ) {
    final artistMap = <int, _ArtistAggregator>{};

    for (final record in records) {
      final agg = artistMap.putIfAbsent(
        record.artistId,
        () => _ArtistAggregator(record.artistId, record.artistName),
      );
      agg.playCount++;
      agg.listenSeconds += record.listenedSeconds;
    }

    final sorted = artistMap.values.toList()
      ..sort((a, b) => b.playCount.compareTo(a.playCount));

    return sorted.take(limit).map((agg) {
      return ArtistStat(
        artistId: agg.artistId,
        name: agg.name,
        playCount: agg.playCount,
        listenTime: Duration(seconds: agg.listenSeconds),
      );
    }).toList();
  }

  /// Returns the top tracks by play count.
  List<TrackStat> _computeTopTracks(List<ListeningRecord> records, int limit) {
    final trackMap = <int, _TrackAggregator>{};

    for (final record in records) {
      final agg = trackMap.putIfAbsent(
        record.trackId,
        () => _TrackAggregator(
          record.trackId,
          record.trackTitle,
          record.artistName,
          record.albumId,
        ),
      );
      agg.playCount++;
      agg.listenSeconds += record.listenedSeconds;
    }

    final sorted = trackMap.values.toList()
      ..sort((a, b) => b.playCount.compareTo(a.playCount));

    return sorted.take(limit).map((agg) {
      return TrackStat(
        trackId: agg.trackId,
        title: agg.title,
        artistName: agg.artistName,
        albumId: agg.albumId,
        playCount: agg.playCount,
        listenTime: Duration(seconds: agg.listenSeconds),
      );
    }).toList();
  }

  /// Returns the top albums by play count.
  List<AlbumStat> _computeTopAlbums(List<ListeningRecord> records, int limit) {
    final albumMap = <int, _AlbumAggregator>{};

    for (final record in records) {
      final albumId = record.albumId;
      if (albumId == null) continue;

      final agg = albumMap.putIfAbsent(
        albumId,
        () => _AlbumAggregator(
          albumId,
          record.albumTitle ?? 'Unknown Album',
          record.artistName,
        ),
      );
      agg.playCount++;
      agg.listenSeconds += record.listenedSeconds;
    }

    final sorted = albumMap.values.toList()
      ..sort((a, b) => b.playCount.compareTo(a.playCount));

    return sorted.take(limit).map((agg) {
      return AlbumStat(
        albumId: agg.albumId,
        title: agg.title,
        artistName: agg.artistName,
        playCount: agg.playCount,
        listenTime: Duration(seconds: agg.listenSeconds),
      );
    }).toList();
  }

  /// Computes listening streaks.
  /// Returns (currentStreak, currentStreakStart, longestStreak).
  Future<(int, DateTime?, int)> _computeStreaks() async {
    final days = await _repository.getDistinctListeningDays();
    if (days.isEmpty) return (0, null, 0);

    final sortedDays = days.toList()..sort();
    final today = DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);

    // Calculate current streak (working backwards from today)
    int currentStreak = 0;
    DateTime? currentStreakStart;
    var checkDate = todayDate;

    while (days.contains(checkDate) ||
        days.contains(checkDate.subtract(const Duration(days: 1)))) {
      if (days.contains(checkDate)) {
        currentStreak++;
        currentStreakStart = checkDate;
      }
      checkDate = checkDate.subtract(const Duration(days: 1));
      if (!days.contains(checkDate) && !days.contains(todayDate)) break;
    }

    // Calculate longest streak
    int longestStreak = 0;
    int tempStreak = 1;

    for (int i = 1; i < sortedDays.length; i++) {
      final diff = sortedDays[i].difference(sortedDays[i - 1]).inDays;
      if (diff == 1) {
        tempStreak++;
      } else {
        if (tempStreak > longestStreak) longestStreak = tempStreak;
        tempStreak = 1;
      }
    }
    if (tempStreak > longestStreak) longestStreak = tempStreak;

    if (currentStreak > longestStreak) longestStreak = currentStreak;

    return (currentStreak, currentStreakStart, longestStreak);
  }

  /// Computes listening time by weekday.
  Map<int, Duration> _computeWeekdayDistribution(
    List<ListeningRecord> records,
  ) {
    final dist = <int, int>{};
    for (final record in records) {
      final weekday = record.timestamp.weekday; // 1-7
      dist[weekday] = (dist[weekday] ?? 0) + record.listenedSeconds;
    }
    return dist.map((k, v) => MapEntry(k, Duration(seconds: v)));
  }

  /// Computes listening time by hour of day.
  Map<int, Duration> _computeHourlyDistribution(List<ListeningRecord> records) {
    final dist = <int, int>{};
    for (final record in records) {
      final hour = record.timestamp.hour; // 0-23
      dist[hour] = (dist[hour] ?? 0) + record.listenedSeconds;
    }
    return dist.map((k, v) => MapEntry(k, Duration(seconds: v)));
  }

  /// Gets listening time within a date range.
  Duration _getListeningTimeInRange(
    List<ListeningRecord> records,
    DateTime start,
    DateTime end,
  ) {
    var total = 0;
    for (final record in records) {
      if (record.timestamp.isAfter(start) && record.timestamp.isBefore(end)) {
        total += record.listenedSeconds;
      }
    }
    return Duration(seconds: total);
  }

  /// Gets the start of the week (Monday) for the given date.
  DateTime _getStartOfWeek(DateTime date) {
    final weekday = date.weekday;
    return DateTime(date.year, date.month, date.day - (weekday - 1));
  }
}

// Helper aggregator classes
class _ArtistAggregator {
  _ArtistAggregator(this.artistId, this.name);
  final int artistId;
  final String name;
  int playCount = 0;
  int listenSeconds = 0;
}

class _TrackAggregator {
  _TrackAggregator(this.trackId, this.title, this.artistName, this.albumId);
  final int trackId;
  final String title;
  final String artistName;
  final int? albumId;
  int playCount = 0;
  int listenSeconds = 0;
}

class _AlbumAggregator {
  _AlbumAggregator(this.albumId, this.title, this.artistName);
  final int albumId;
  final String title;
  final String artistName;
  int playCount = 0;
  int listenSeconds = 0;
}
