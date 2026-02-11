/// Default configuration values used throughout the app.
///
/// Centralizes magic numbers and configurable defaults for easier
/// maintenance and potential future user configuration.
abstract final class AppDefaults {
  // ---------------------------------------------------------------------------
  // History & Storage
  // ---------------------------------------------------------------------------

  /// Maximum number of play history entries to keep.
  static const int maxHistoryEntries = 200;

  /// Maximum number of recent searches to store.
  static const int maxRecentSearches = 20;

  // ---------------------------------------------------------------------------
  // Caching
  // ---------------------------------------------------------------------------

  /// Search results cache size (number of queries).
  static const int searchCacheMaxSize = 100;

  /// Search results cache TTL.
  static const Duration searchCacheDuration = Duration(minutes: 5);

  /// Lyrics cache TTL.
  static const Duration lyricsCacheTtl = Duration(hours: 24);

  // ---------------------------------------------------------------------------
  // Stats & Analytics
  // ---------------------------------------------------------------------------

  /// Number of days to retain detailed listening stats.
  static const int statsRetentionDays = 90;

  /// Maximum detailed listening records to store.
  static const int maxDetailedStatsRecords = 10000;

  // ---------------------------------------------------------------------------
  // Playback
  // ---------------------------------------------------------------------------

  /// Stream URL expiry time in minutes.
  static const int streamUrlExpiryMinutes = 5;

  /// Number of upcoming tracks to pre-resolve URLs for.
  static const int preResolveWindowSize = 2;

  // ---------------------------------------------------------------------------
  // UI Colors
  // ---------------------------------------------------------------------------

  /// Gold color used to indicate lossless audio quality.
  static const int losslessGoldColorValue = 0xFFFFD54F;

  // ---------------------------------------------------------------------------
  // UI & Scroll Behavior
  // ---------------------------------------------------------------------------

  /// Scroll threshold in pixels before loading more items.
  static const double scrollLoadMoreThreshold = 300.0;

  /// Auto-dismiss duration for resume playback prompt in seconds.
  static const int resumePromptAutoDismissSeconds = 10;

  /// Stats page refresh interval in milliseconds.
  static const int statsRefreshIntervalMs = 1000;
}
