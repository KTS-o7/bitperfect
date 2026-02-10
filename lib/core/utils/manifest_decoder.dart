import 'dart:convert';

import '../network/api_exceptions.dart';

// ---------------------------------------------------------------------------
// ManifestData — decoded stream manifest
// ---------------------------------------------------------------------------

/// Holds the decoded fields from the base64-encoded manifest returned by the
/// `/track/` endpoint.
class ManifestData {
  const ManifestData({
    required this.url,
    this.codec,
    this.bitDepth,
    this.sampleRate,
    this.mimeType,
  });

  /// The actual stream URL to pass to the audio player.
  final String url;

  /// Audio codec (e.g. `"flac"`, `"aac"`).
  final String? codec;

  /// Bit depth (e.g. 16, 24). May be `null` for lossy codecs.
  final int? bitDepth;

  /// Sample rate in Hz (e.g. 44100, 96000). May be `null` for lossy codecs.
  final int? sampleRate;

  /// MIME type of the stream (e.g. `"audio/flac"`).
  final String? mimeType;

  /// Serialise to a JSON-encodable map.
  Map<String, dynamic> toJson() {
    return {
      'url': url,
      if (codec != null) 'codec': codec,
      if (bitDepth != null) 'bitDepth': bitDepth,
      if (sampleRate != null) 'sampleRate': sampleRate,
      if (mimeType != null) 'mimeType': mimeType,
    };
  }

  /// Deserialise from a JSON map.
  ///
  /// Handles two formats:
  ///   - `"url"` field (singular string)
  ///   - `"urls"` field (array of strings — first entry is used)
  factory ManifestData.fromJson(Map<String, dynamic> json) {
    // Try singular `url` first, then fall back to `urls` array.
    String? url = json['url'] as String?;
    if (url == null || url.isEmpty) {
      final urls = json['urls'] as List<dynamic>?;
      if (urls != null && urls.isNotEmpty) {
        url = urls.first as String;
      }
    }

    if (url == null || url.isEmpty) {
      throw const ManifestDecodeException(
        message: 'Manifest JSON does not contain a valid "url" or "urls" field.',
      );
    }

    return ManifestData(
      url: url,
      codec: (json['codecs'] as String?) ?? (json['codec'] as String?),
      bitDepth: _parseInt(json['bitDepth']),
      sampleRate: _parseInt(json['sampleRate']),
      mimeType: json['mimeType'] as String?,
    );
  }

  /// Safely parse an int from a value that might be int, String, or null.
  static int? _parseInt(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
  }

  @override
  String toString() =>
      'ManifestData(url: $url, codec: $codec, '
      'bitDepth: $bitDepth, sampleRate: $sampleRate, mimeType: $mimeType)';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ManifestData &&
          runtimeType == other.runtimeType &&
          url == other.url &&
          codec == other.codec &&
          bitDepth == other.bitDepth &&
          sampleRate == other.sampleRate &&
          mimeType == other.mimeType;

  @override
  int get hashCode => Object.hash(url, codec, bitDepth, sampleRate, mimeType);
}

// ---------------------------------------------------------------------------
// Decoder function
// ---------------------------------------------------------------------------

/// Decodes the base64-encoded manifest string returned by the `/track/`
/// endpoint and extracts the stream URL and audio metadata.
///
/// The manifest is expected to be a base64-encoded JSON string with at least
/// a `url` field.
///
/// Throws [ManifestDecodeException] if decoding or parsing fails.
ManifestData decodeManifest(String base64Manifest) {
  if (base64Manifest.isEmpty) {
    throw const ManifestDecodeException(
      message: 'Manifest string is empty.',
    );
  }

  // ------ Step 1: Base64 decode ------
  String decoded;
  try {
    // The manifest may use URL-safe base64 or standard base64. Normalize
    // padding and attempt decoding.
    final normalized = _normalizeBase64(base64Manifest.trim());
    final bytes = base64Decode(normalized);
    decoded = utf8.decode(bytes);
  } catch (e) {
    throw ManifestDecodeException(
      message: 'Failed to base64-decode manifest: $e',
      rawManifest: base64Manifest,
    );
  }

  // ------ Step 2: JSON parse ------
  Map<String, dynamic> json;
  try {
    final parsed = jsonDecode(decoded);
    if (parsed is! Map<String, dynamic>) {
      throw const FormatException('Decoded manifest is not a JSON object.');
    }
    json = parsed;
  } catch (e) {
    throw ManifestDecodeException(
      message: 'Failed to parse decoded manifest as JSON: $e',
      rawManifest: decoded,
    );
  }

  // ------ Step 3: Extract fields ------
  try {
    return ManifestData.fromJson(json);
  } on ManifestDecodeException {
    rethrow;
  } catch (e) {
    throw ManifestDecodeException(
      message: 'Failed to extract manifest fields: $e',
      rawManifest: decoded,
    );
  }
}

/// Normalizes a base64 string by converting URL-safe characters and adding
/// missing padding.
String _normalizeBase64(String input) {
  // Replace URL-safe characters.
  String s = input.replaceAll('-', '+').replaceAll('_', '/');

  // Add padding if necessary.
  final remainder = s.length % 4;
  if (remainder != 0) {
    s = s.padRight(s.length + (4 - remainder), '=');
  }

  return s;
}
