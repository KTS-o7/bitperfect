import 'lyrics_line.dart';

/// A collection of [LyricsLine] entries associated with a specific track.
///
/// Supports both time-synced lyrics (where each line has timing data) and
/// plain/static lyrics (where timing data is absent or unreliable).
class SyncedLyrics {
  const SyncedLyrics({
    required this.trackId,
    required this.lines,
    required this.isTimeSynced,
  });

  /// The ID of the track these lyrics belong to.
  final int trackId;

  /// Ordered list of lyric lines, sorted by [LyricsLine.startTime].
  final List<LyricsLine> lines;

  /// Whether these lyrics contain reliable timing information.
  ///
  /// When `false`, the lyrics should be displayed as a static block of text
  /// rather than scrolling in sync with playback.
  final bool isTimeSynced;

  // ---------------------------------------------------------------------------
  // Lookup helpers
  // ---------------------------------------------------------------------------

  /// Returns the [LyricsLine] that should be displayed at the given playback
  /// [position], or `null` if no line is active at that point.
  ///
  /// Uses a reverse linear scan since the current position is typically near
  /// the end of the already-passed lines.
  LyricsLine? getLineAt(Duration position) {
    final index = getLineIndexAt(position);
    if (index == null) return null;
    return lines[index];
  }

  /// Returns the index of the [LyricsLine] that should be highlighted at the
  /// given playback [position], or `null` if no line matches.
  ///
  /// A line is considered "current" when:
  ///   - [position] >= line.startTime
  ///   - AND either line.endTime is null (use next line's start) or
  ///     position < line.endTime
  ///
  /// For lines without explicit [endTime], the line is active from its
  /// [startTime] until the next line's [startTime].
  int? getLineIndexAt(Duration position) {
    if (lines.isEmpty) return null;

    // Reverse scan: find the last line whose startTime <= position.
    for (int i = lines.length - 1; i >= 0; i--) {
      final line = lines[i];
      if (position >= line.startTime) {
        // If the line has an explicit end time, check it.
        if (line.endTime != null && position >= line.endTime!) {
          // Position is past this line's end time.
          // It might be in a gap between this line and the next.
          return null;
        }
        return i;
      }
    }

    return null;
  }

  // ---------------------------------------------------------------------------
  // Debugging
  // ---------------------------------------------------------------------------

  @override
  String toString() =>
      'SyncedLyrics(trackId: $trackId, lines: ${lines.length}, '
      'synced: $isTimeSynced)';
}
