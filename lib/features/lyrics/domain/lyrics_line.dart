/// Represents a single line of lyrics with optional timing information.
///
/// When parsed from LRC format, both [startTime] and optionally [endTime] are
/// populated. For plain-text lyrics only [text] is meaningful.
class LyricsLine {
  const LyricsLine({
    required this.startTime,
    this.endTime,
    required this.text,
  });

  /// The timestamp at which this line should begin displaying.
  final Duration startTime;

  /// The timestamp at which this line ends (if available).
  ///
  /// When `null`, the line is assumed to last until the next line's [startTime].
  final Duration? endTime;

  /// The lyric text content for this line.
  final String text;

  // ---------------------------------------------------------------------------
  // JSON serialisation
  // ---------------------------------------------------------------------------

  /// Parses a [LyricsLine] from a JSON map.
  ///
  /// Expected shape:
  /// ```json
  /// {
  ///   "startTimeMs": 12340,
  ///   "endTimeMs": 15670,       // optional
  ///   "text": "Some lyric text"
  /// }
  /// ```
  ///
  /// Also supports integer millisecond values or string millisecond values.
  factory LyricsLine.fromJson(Map<String, dynamic> json) {
    return LyricsLine(
      startTime: Duration(
        milliseconds: _parseMs(json['startTimeMs'] ?? json['startTime'] ?? 0),
      ),
      endTime: json['endTimeMs'] != null || json['endTime'] != null
          ? Duration(
              milliseconds:
                  _parseMs(json['endTimeMs'] ?? json['endTime'] ?? 0),
            )
          : null,
      text: (json['text'] as String?) ?? (json['words'] as String?) ?? '',
    );
  }

  /// Serialises this line to a JSON-compatible map.
  Map<String, dynamic> toJson() {
    return {
      'startTimeMs': startTime.inMilliseconds,
      if (endTime != null) 'endTimeMs': endTime!.inMilliseconds,
      'text': text,
    };
  }

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------

  /// Parse an integer or string millisecond value.
  static int _parseMs(dynamic value) {
    if (value is int) return value;
    if (value is double) return value.toInt();
    if (value is String) return int.tryParse(value) ?? 0;
    return 0;
  }

  // ---------------------------------------------------------------------------
  // Equality & debugging
  // ---------------------------------------------------------------------------

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LyricsLine &&
          runtimeType == other.runtimeType &&
          startTime == other.startTime &&
          text == other.text;

  @override
  int get hashCode => Object.hash(startTime, text);

  @override
  String toString() =>
      'LyricsLine(start: ${startTime.inMilliseconds}ms, text: "$text")';
}
