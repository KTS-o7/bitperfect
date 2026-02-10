/// Aggregated listening statistics computed from listening records.
class ListeningStats {
  const ListeningStats({
    required this.totalListeningTime,
    required this.totalTracksPlayed,
    required this.totalCompletedTracks,
    required this.topArtists,
    required this.topTracks,
    required this.topAlbums,
    required this.currentStreakDays,
    this.currentStreakStart,
    required this.longestStreakDays,
    required this.weekdayDistribution,
    required this.hourlyDistribution,
    required this.thisWeekTime,
    required this.lastWeekTime,
    required this.thisMonthTime,
    required this.lastMonthTime,
  });

  /// Total time spent listening across all records.
  final Duration totalListeningTime;

  /// Total number of track plays.
  final int totalTracksPlayed;

  /// Number of tracks listened to completion (>= 90%).
  final int totalCompletedTracks;

  /// Top artists by play count.
  final List<ArtistStat> topArtists;

  /// Top tracks by play count.
  final List<TrackStat> topTracks;

  /// Top albums by play count.
  final List<AlbumStat> topAlbums;

  /// Current consecutive days with listening activity.
  final int currentStreakDays;

  /// Start date of the current streak.
  final DateTime? currentStreakStart;

  /// Longest streak ever recorded.
  final int longestStreakDays;

  /// Listening time by weekday (1=Monday, 7=Sunday).
  final Map<int, Duration> weekdayDistribution;

  /// Listening time by hour of day (0-23).
  final Map<int, Duration> hourlyDistribution;

  /// Listening time in the current week (Monday to now).
  final Duration thisWeekTime;

  /// Listening time in the previous week.
  final Duration lastWeekTime;

  /// Listening time in the current month.
  final Duration thisMonthTime;

  /// Listening time in the previous month.
  final Duration lastMonthTime;

  /// Empty stats for initial state.
  static const empty = ListeningStats(
    totalListeningTime: Duration.zero,
    totalTracksPlayed: 0,
    totalCompletedTracks: 0,
    topArtists: [],
    topTracks: [],
    topAlbums: [],
    currentStreakDays: 0,
    currentStreakStart: null,
    longestStreakDays: 0,
    weekdayDistribution: {},
    hourlyDistribution: {},
    thisWeekTime: Duration.zero,
    lastWeekTime: Duration.zero,
    thisMonthTime: Duration.zero,
    lastMonthTime: Duration.zero,
  );

  /// Completion rate as a percentage (0-100).
  double get completionRate {
    if (totalTracksPlayed == 0) return 0;
    return (totalCompletedTracks / totalTracksPlayed) * 100;
  }

  /// Peak listening hour (0-23), or null if no data.
  int? get peakHour {
    if (hourlyDistribution.isEmpty) return null;
    return hourlyDistribution.entries
        .reduce((a, b) => a.value > b.value ? a : b)
        .key;
  }

  /// Most active weekday (1-7), or null if no data.
  int? get peakWeekday {
    if (weekdayDistribution.isEmpty) return null;
    return weekdayDistribution.entries
        .reduce((a, b) => a.value > b.value ? a : b)
        .key;
  }

  /// Difference between this week and last week.
  Duration get weekOverWeekDelta => thisWeekTime - lastWeekTime;

  /// Whether listening time increased compared to last week.
  bool get isUpFromLastWeek => thisWeekTime > lastWeekTime;
}

/// Statistics for a single artist.
class ArtistStat {
  const ArtistStat({
    required this.artistId,
    required this.name,
    required this.playCount,
    required this.listenTime,
  });

  final int artistId;
  final String name;
  final int playCount;
  final Duration listenTime;
}

/// Statistics for a single track.
class TrackStat {
  const TrackStat({
    required this.trackId,
    required this.title,
    required this.artistName,
    this.albumId,
    required this.playCount,
    required this.listenTime,
  });

  final int trackId;
  final String title;
  final String artistName;
  final int? albumId;
  final int playCount;
  final Duration listenTime;
}

/// Statistics for a single album.
class AlbumStat {
  const AlbumStat({
    required this.albumId,
    required this.title,
    required this.artistName,
    required this.playCount,
    required this.listenTime,
  });

  final int albumId;
  final String title;
  final String artistName;
  final int playCount;
  final Duration listenTime;
}
