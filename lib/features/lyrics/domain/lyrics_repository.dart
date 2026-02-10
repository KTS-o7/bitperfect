import 'synced_lyrics.dart';

/// Contract for fetching lyrics for a given track.
///
/// Implementations may combine remote API calls with local caching.
abstract class LyricsRepository {
  /// Fetches lyrics for the track identified by [trackId].
  ///
  /// [trackTitle] and [artistName] are provided as fallback search parameters
  /// in case the API does not support lookup by ID alone.
  ///
  /// Returns `null` if no lyrics are available for the requested track.
  Future<SyncedLyrics?> getLyrics(
    int trackId,
    String trackTitle,
    String artistName,
  );
}
