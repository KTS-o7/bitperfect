import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import 'package:bitperfect/core/constants/api_constants.dart';
import 'package:bitperfect/features/lyrics/domain/lyrics_line.dart';
import 'package:bitperfect/features/lyrics/domain/synced_lyrics.dart';

/// Remote data source that fetches lyrics from the dedicated lyrics API.
///
/// This uses its own [Dio] instance rather than the app's [FailoverClient]
/// because the lyrics endpoint (`lyricsplus.prjktla.workers.dev`) is a
/// separate service from the music streaming API servers.
class LyricsRemoteDatasource {
  LyricsRemoteDatasource({Dio? dio}) : _dio = dio ?? Dio() {
    // Set default timeouts to prevent hanging requests.
    _dio.options.connectTimeout = const Duration(seconds: 10);
    _dio.options.receiveTimeout = const Duration(seconds: 30);
    _dio.options.sendTimeout = const Duration(seconds: 10);
  }

  final Dio _dio;

  /// Fetches lyrics for the given track.
  ///
  /// Tries fetching by [trackId] first. Falls back to [trackTitle] and
  /// [artistName] as search parameters if needed.
  ///
  /// Returns a [SyncedLyrics] object or `null` if no lyrics are found.
  Future<SyncedLyrics?> fetchLyrics(
    int trackId,
    String trackTitle,
    String artistName,
  ) async {
    try {
      // Primary attempt: fetch by track ID.
      final response = await _dio.get<dynamic>(
        ApiConstants.lyricsUrl,
        queryParameters: {
          'id': trackId,
          'title': trackTitle,
          'artist': artistName,
        },
        options: Options(
          receiveTimeout: const Duration(seconds: 10),
          connectTimeout: const Duration(seconds: 10),
        ),
      );

      if (response.statusCode != 200 || response.data == null) {
        return null;
      }

      return _parseLyricsResponse(response.data, trackId);
    } on DioException catch (e) {
      // 404 means no lyrics found — this is expected, not an error.
      if (e.response?.statusCode == 404) return null;

      // For other errors, try the fallback approach with title + artist only.
      try {
        final fallbackResponse = await _dio.get<dynamic>(
          ApiConstants.lyricsUrl,
          queryParameters: {'title': trackTitle, 'artist': artistName},
          options: Options(
            receiveTimeout: const Duration(seconds: 10),
            connectTimeout: const Duration(seconds: 10),
          ),
        );

        if (fallbackResponse.statusCode != 200 ||
            fallbackResponse.data == null) {
          return null;
        }

        return _parseLyricsResponse(fallbackResponse.data, trackId);
      } catch (e) {
        debugPrint('[BitPerfect] Lyrics fallback fetch failed: $e');
        return null;
      }
    } catch (e) {
      debugPrint('[BitPerfect] Lyrics fetch failed: $e');
      return null;
    }
  }

  /// Parses the API response into a [SyncedLyrics] object.
  ///
  /// Handles multiple response formats:
  /// 1. JSON object with a `lyrics` array of line objects
  /// 2. JSON object with an `lrc` string field containing LRC-format lyrics
  /// 3. JSON object with a `syncedLyrics` string field (LRC format)
  /// 4. JSON object with a `plainLyrics` string field (unsynced)
  SyncedLyrics? _parseLyricsResponse(dynamic data, int trackId) {
    if (data == null) return null;

    // If data is a String, try parsing as LRC directly.
    if (data is String) {
      return _parseLrcString(data, trackId);
    }

    if (data is! Map<String, dynamic>) return null;

    // --- Format 1: JSON array of line objects --------------------------------
    final lyricsArray = data['lyrics'] as List<dynamic>?;
    if (lyricsArray != null && lyricsArray.isNotEmpty) {
      final lines = <LyricsLine>[];
      bool hasTimingData = false;

      for (final item in lyricsArray) {
        if (item is Map<String, dynamic>) {
          final line = LyricsLine.fromJson(item);
          if (line.text.isNotEmpty) {
            lines.add(line);
            if (line.startTime.inMilliseconds > 0) {
              hasTimingData = true;
            }
          }
        }
      }

      if (lines.isNotEmpty) {
        lines.sort((a, b) => a.startTime.compareTo(b.startTime));
        return SyncedLyrics(
          trackId: trackId,
          lines: lines,
          isTimeSynced: hasTimingData,
        );
      }
    }

    // --- Format 2: LRC string in `lrc` field ---------------------------------
    final lrcString = data['lrc'] as String?;
    if (lrcString != null && lrcString.isNotEmpty) {
      final result = _parseLrcString(lrcString, trackId);
      if (result != null) return result;
    }

    // --- Format 3: LRC string in `syncedLyrics` field ------------------------
    final syncedLyrics = data['syncedLyrics'] as String?;
    if (syncedLyrics != null && syncedLyrics.isNotEmpty) {
      final result = _parseLrcString(syncedLyrics, trackId);
      if (result != null) return result;
    }

    // --- Format 4: Plain lyrics (no timing) ----------------------------------
    final plainLyrics = data['plainLyrics'] as String?;
    if (plainLyrics != null && plainLyrics.isNotEmpty) {
      final lines = plainLyrics
          .split('\n')
          .where((line) => line.trim().isNotEmpty)
          .toList();

      if (lines.isNotEmpty) {
        return SyncedLyrics(
          trackId: trackId,
          lines: lines
              .map(
                (text) =>
                    LyricsLine(startTime: Duration.zero, text: text.trim()),
              )
              .toList(),
          isTimeSynced: false,
        );
      }
    }

    return null;
  }

  /// Parses an LRC-format string into [SyncedLyrics].
  ///
  /// LRC format: `[mm:ss.xx] lyric text` where `mm` is minutes, `ss` is
  /// seconds, and `xx` is hundredths of a second.
  ///
  /// Also handles `[mm:ss.xxx]` (milliseconds) format.
  SyncedLyrics? _parseLrcString(String lrc, int trackId) {
    final lines = <LyricsLine>[];

    // Regex matches: [mm:ss.xx] or [mm:ss.xxx] or [mm:ss]
    final linePattern = RegExp(r'\[(\d+):(\d+)(?:\.(\d+))?\]\s*(.*)');

    for (final rawLine in lrc.split('\n')) {
      final match = linePattern.firstMatch(rawLine.trim());
      if (match == null) continue;

      final minutes = int.parse(match.group(1)!);
      final seconds = int.parse(match.group(2)!);
      final fractionStr = match.group(3) ?? '0';
      final text = match.group(4)?.trim() ?? '';

      // Normalise the fractional part to milliseconds.
      int millis;
      if (fractionStr.length <= 2) {
        // Hundredths of a second (e.g. "45" => 450ms).
        millis = int.parse(fractionStr.padRight(2, '0')) * 10;
      } else {
        // Milliseconds (e.g. "456").
        millis = int.parse(fractionStr.padRight(3, '0').substring(0, 3));
      }

      final startTime = Duration(
        minutes: minutes,
        seconds: seconds,
        milliseconds: millis,
      );

      // Skip empty instrumental lines but keep the timestamp.
      if (text.isEmpty) continue;

      lines.add(LyricsLine(startTime: startTime, text: text));
    }

    if (lines.isEmpty) return null;

    // Sort by start time.
    lines.sort((a, b) => a.startTime.compareTo(b.startTime));

    return SyncedLyrics(trackId: trackId, lines: lines, isTimeSynced: true);
  }

  /// Disposes the underlying Dio client.
  void dispose() {
    _dio.close(force: true);
  }
}
