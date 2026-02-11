import 'package:bitperfect/core/constants/app_defaults.dart';
import 'package:bitperfect/core/utils/manifest_decoder.dart';

/// Represents a resolved stream manifest containing the actual audio URL
/// and metadata about the stream.
///
/// A manifest is considered expired after 5 minutes, at which point it
/// should be re-resolved before attempting playback.
class StreamManifest {
  const StreamManifest({
    required this.url,
    this.codec,
    this.bitDepth,
    this.sampleRate,
    required this.qualityTier,
    this.mimeType,
    this.serverUrl,
    required this.resolvedAt,
  });

  /// The actual stream URL to pass to the audio player.
  final String url;

  /// Audio codec identifier (e.g. "mp4a.40.2", "flac").
  final String? codec;

  /// Bit depth (e.g. 16, 24). Typically only present for lossless streams.
  final int? bitDepth;

  /// Sample rate in Hz (e.g. 44100, 96000). Typically only present for
  /// lossless streams.
  final int? sampleRate;

  /// The quality tier string that was used in the API request
  /// (e.g. "HIGH", "LOSSLESS").
  final String qualityTier;

  /// MIME type of the audio stream (e.g. "audio/mp4", "audio/flac").
  final String? mimeType;

  /// The base URL of the server instance that resolved this manifest.
  final String? serverUrl;

  /// Timestamp when this manifest was fetched from the server.
  final DateTime resolvedAt;

  /// Whether this manifest has expired and needs to be re-resolved.
  ///
  /// Stream URLs typically expire after a few minutes. We use a conservative
  /// 5-minute window.
  bool get isExpired =>
      DateTime.now().difference(resolvedAt).inMinutes >=
      AppDefaults.streamUrlExpiryMinutes;

  // ---------------------------------------------------------------------------
  // Factory: from API response
  // ---------------------------------------------------------------------------

  /// Creates a [StreamManifest] from the `data` object of the `/track/` API
  /// response.
  ///
  /// Handles two manifest formats:
  ///   1. **JSON object** — `data['manifest']` is a `Map` with a `urls` array
  ///      and optional `codecs`/`mimeType` fields.
  ///   2. **Base64 string** — `data['manifest']` is a base64-encoded JSON
  ///      string (used for FLAC/lossless). Decoded via [decodeManifest].
  factory StreamManifest.fromApiResponse(
    Map<String, dynamic> data,
    String qualityTier,
    String serverUrl,
  ) {
    final manifest = data['manifest'];

    if (manifest is Map<String, dynamic>) {
      // ------------------------------------------------------------------
      // Format 1: JSON object with `urls` array
      // ------------------------------------------------------------------
      final urls = manifest['urls'] as List<dynamic>?;
      if (urls == null || urls.isEmpty) {
        throw const FormatException(
          'Manifest JSON object does not contain a non-empty "urls" array.',
        );
      }

      final streamUrl = urls.first as String;
      final codecs = manifest['codecs'] as String?;
      final manifestMimeType = manifest['mimeType'] as String?;

      return StreamManifest(
        url: streamUrl,
        codec: codecs,
        bitDepth: null,
        sampleRate: null,
        qualityTier: qualityTier,
        mimeType: manifestMimeType,
        serverUrl: serverUrl,
        resolvedAt: DateTime.now(),
      );
    } else if (manifest is String) {
      // ------------------------------------------------------------------
      // Format 2: Base64-encoded JSON string
      // ------------------------------------------------------------------
      final decoded = decodeManifest(manifest);

      return StreamManifest(
        url: decoded.url,
        codec: decoded.codec,
        bitDepth: decoded.bitDepth,
        sampleRate: decoded.sampleRate,
        qualityTier: qualityTier,
        mimeType: decoded.mimeType,
        serverUrl: serverUrl,
        resolvedAt: DateTime.now(),
      );
    } else {
      throw FormatException(
        'Unexpected manifest type: ${manifest.runtimeType}. '
        'Expected a Map or a base64-encoded String.',
      );
    }
  }

  // ---------------------------------------------------------------------------
  // JSON serialisation
  // ---------------------------------------------------------------------------

  /// Serialises this manifest to a JSON-compatible map.
  Map<String, dynamic> toJson() {
    return {
      'url': url,
      if (codec != null) 'codec': codec,
      if (bitDepth != null) 'bitDepth': bitDepth,
      if (sampleRate != null) 'sampleRate': sampleRate,
      'qualityTier': qualityTier,
      if (mimeType != null) 'mimeType': mimeType,
      if (serverUrl != null) 'serverUrl': serverUrl,
      'resolvedAt': resolvedAt.toIso8601String(),
    };
  }

  /// Deserialises a [StreamManifest] from a JSON map.
  factory StreamManifest.fromJson(Map<String, dynamic> json) {
    return StreamManifest(
      url: json['url'] as String,
      codec: json['codec'] as String?,
      bitDepth: json['bitDepth'] as int?,
      sampleRate: json['sampleRate'] as int?,
      qualityTier: json['qualityTier'] as String,
      mimeType: json['mimeType'] as String?,
      serverUrl: json['serverUrl'] as String?,
      resolvedAt: DateTime.parse(json['resolvedAt'] as String),
    );
  }

  // ---------------------------------------------------------------------------
  // Equality & debugging
  // ---------------------------------------------------------------------------

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is StreamManifest &&
          runtimeType == other.runtimeType &&
          url == other.url &&
          qualityTier == other.qualityTier;

  @override
  int get hashCode => Object.hash(url, qualityTier);

  @override
  String toString() =>
      'StreamManifest(url: ${url.length > 60 ? '${url.substring(0, 60)}...' : url}, '
      'codec: $codec, quality: $qualityTier, '
      'expired: $isExpired)';
}
