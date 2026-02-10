/// Audio quality tiers used as the `quality` parameter in the `/track/` endpoint.
///
/// Each tier corresponds to a specific codec and bitrate/resolution combination
/// provided by the streaming backend.
enum QualityTier {
  /// FLAC — up to 24-bit / 192 kHz (Hi-Res).
  hiResLossless(
    apiValue: 'HI_RES_LOSSLESS',
    label: 'Hi-Res Lossless',
    shortLabel: 'Hi-Res',
    codec: 'FLAC',
    description: 'FLAC up to 24-bit/192kHz',
    maxBitDepth: 24,
    maxSampleRate: 192000,
  ),

  /// FLAC — 16-bit / 44.1 kHz (CD quality).
  lossless(
    apiValue: 'LOSSLESS',
    label: 'Lossless',
    shortLabel: 'CD',
    codec: 'FLAC',
    description: 'FLAC 16-bit/44.1kHz (CD quality)',
    maxBitDepth: 16,
    maxSampleRate: 44100,
  ),

  /// AAC — 320 kbps.
  high(
    apiValue: 'HIGH',
    label: 'High',
    shortLabel: 'High',
    codec: 'AAC',
    description: 'AAC 320kbps',
    maxBitDepth: null,
    maxSampleRate: null,
    bitrateKbps: 320,
  ),

  /// AAC — 96 kbps.
  low(
    apiValue: 'LOW',
    label: 'Low',
    shortLabel: 'Low',
    codec: 'AAC',
    description: 'AAC 96kbps',
    maxBitDepth: null,
    maxSampleRate: null,
    bitrateKbps: 96,
  );

  const QualityTier({
    required this.apiValue,
    required this.label,
    required this.shortLabel,
    required this.codec,
    required this.description,
    required this.maxBitDepth,
    required this.maxSampleRate,
    this.bitrateKbps,
  });

  /// The value sent as the `quality` query parameter to the API.
  final String apiValue;

  /// Human-readable full label (e.g. "Hi-Res Lossless").
  final String label;

  /// Short label for compact UI elements (e.g. "Hi-Res").
  final String shortLabel;

  /// Audio codec name (e.g. "FLAC", "AAC").
  final String codec;

  /// One-line description of the tier.
  final String description;

  /// Maximum bit depth (for lossless tiers), or `null` for lossy.
  final int? maxBitDepth;

  /// Maximum sample rate in Hz (for lossless tiers), or `null` for lossy.
  final int? maxSampleRate;

  /// Bitrate in kbps (for lossy tiers), or `null` for lossless.
  final int? bitrateKbps;

  /// Whether this tier delivers lossless audio.
  bool get isLossless => maxBitDepth != null;

  /// Whether this tier delivers lossy (compressed) audio.
  bool get isLossy => !isLossless;

  /// The next lower quality tier to try if this tier is unavailable.
  /// Returns `null` for the lowest tier (no further fallback).
  QualityTier? get fallbackTier {
    switch (this) {
      case QualityTier.hiResLossless:
        return QualityTier.lossless;
      case QualityTier.lossless:
        return QualityTier.high;
      case QualityTier.high:
        return QualityTier.low;
      case QualityTier.low:
        return null;
    }
  }

  /// Look up a [QualityTier] by its API string value.
  ///
  /// Returns `null` if [value] does not match any tier.
  static QualityTier? fromApiValue(String value) {
    for (final tier in QualityTier.values) {
      if (tier.apiValue == value) return tier;
    }
    return null;
  }

  /// Returns the default quality tier ([lossless]).
  static QualityTier get defaultTier => QualityTier.lossless;

  @override
  String toString() => 'QualityTier.$name($apiValue)';
}
