/// Central registry of all API endpoints and server configuration for BitPerfect.
///
/// The app connects to one of several failover server instances. If a server is
/// unreachable or rate-limited the client should try the next one in order.
class ApiConstants {
  ApiConstants._();

  // ---------------------------------------------------------------------------
  // Failover server instances (try in order)
  // ---------------------------------------------------------------------------

  static const List<String> serverUrls = [
    'https://triton.squid.wtf',
    'https://wolf.qqdl.site',
    'https://maus.qqdl.site',
    'https://vogel.qqdl.site',
    'https://katze.qqdl.site',
    'https://hund.qqdl.site',
    'https://tidal.kinoplus.online',
    'https://tidal-api.binimum.org',
  ];

  /// Number of available server instances.
  static int get serverCount => serverUrls.length;

  // ---------------------------------------------------------------------------
  // Search endpoints — GET /search/
  // ---------------------------------------------------------------------------

  /// Search tracks.
  /// Query params: `s` (query), `offset`, `limit`.
  static const String searchTracksPath = '/search/';

  /// Search albums.
  /// Query params: `al` (query), `offset`, `limit`.
  static const String searchAlbumsPath = '/search/';

  /// Search artists.
  /// Query params: `a` (query), `offset`, `limit`.
  static const String searchArtistsPath = '/search/';

  /// Build query parameters for a **track** search.
  static Map<String, dynamic> searchTracksParams(
    String query, {
    int offset = 0,
    int limit = 20,
  }) {
    return {
      's': query,
      'offset': offset,
      'limit': limit,
    };
  }

  /// Build query parameters for an **album** search.
  static Map<String, dynamic> searchAlbumsParams(
    String query, {
    int offset = 0,
    int limit = 20,
  }) {
    return {
      'al': query,
      'offset': offset,
      'limit': limit,
    };
  }

  /// Build query parameters for an **artist** search.
  static Map<String, dynamic> searchArtistsParams(
    String query, {
    int offset = 0,
    int limit = 20,
  }) {
    return {
      'a': query,
      'offset': offset,
      'limit': limit,
    };
  }

  // ---------------------------------------------------------------------------
  // Album detail — GET /album/?id={albumId}
  // ---------------------------------------------------------------------------

  static const String albumDetailPath = '/album/';

  /// Build query parameters for album detail (includes tracklist).
  static Map<String, dynamic> albumDetailParams(String albumId) {
    return {'id': albumId};
  }

  // ---------------------------------------------------------------------------
  // Track stream — GET /track/?id={trackId}&quality={quality}
  // ---------------------------------------------------------------------------

  static const String trackStreamPath = '/track/';

  /// Build query parameters for fetching a track stream manifest.
  ///
  /// [quality] should be one of the values from [QualityTier] (e.g.
  /// `HI_RES_LOSSLESS`, `LOSSLESS`, `HIGH`, `LOW`).
  static Map<String, dynamic> trackStreamParams(
    String trackId,
    String quality,
  ) {
    return {
      'id': trackId,
      'quality': quality,
    };
  }

  // ---------------------------------------------------------------------------
  // Lyrics API
  // ---------------------------------------------------------------------------

  static const String lyricsBaseUrl =
      'https://lyricsplus.prjktla.workers.dev';

  static const String lyricsPath = '/v2/lyrics/get';

  /// Full lyrics endpoint URL.
  static String get lyricsUrl => '$lyricsBaseUrl$lyricsPath';

  // ---------------------------------------------------------------------------
  // Album artwork — Tidal image resources
  // ---------------------------------------------------------------------------

  static const String imageBaseUrl = 'https://resources.tidal.com/images';

  /// Available artwork sizes (pixels).
  static const List<int> availableImageSizes = [80, 160, 320, 640, 750, 1280];

  /// Default image size used when none is specified.
  static const int defaultImageSize = 320;

  // ---------------------------------------------------------------------------
  // Network tuning
  // ---------------------------------------------------------------------------

  /// Maximum number of retries per server instance before moving on.
  static const int maxRetriesPerInstance = 3;

  /// Base delay for exponential backoff (milliseconds).
  static const int baseBackoffMs = 200;

  /// Connection timeout per request (milliseconds).
  static const int connectTimeoutMs = 10000;

  /// Receive timeout per request (milliseconds).
  static const int receiveTimeoutMs = 15000;
}
