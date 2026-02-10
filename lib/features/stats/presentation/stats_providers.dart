import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:bitperfect/core/constants/quality_tiers.dart';
import 'package:bitperfect/features/player/domain/playback_state.dart';
import 'package:bitperfect/features/player/presentation/audio_player_provider.dart';
import 'package:bitperfect/features/search/presentation/search_providers.dart';
import 'package:bitperfect/features/stats/domain/listening_stats.dart';
import 'package:bitperfect/features/stats/domain/listening_stats_service.dart';

// ---------------------------------------------------------------------------
// Stats data model
// ---------------------------------------------------------------------------

/// Immutable snapshot of all "Stats for Nerds" data at a point in time.
class AudioStats {
  const AudioStats({
    // Audio
    this.codec,
    this.qualityTier,
    this.bitDepth,
    this.sampleRate,
    // Stream
    this.bitrateKbps,
    this.bufferHealthSeconds,
    this.mimeType,
    // Network
    this.sourceServerUrl,
    this.apiInstanceUrl,
    this.lastApiLatencyMs,
    // Cache
    this.memoryCacheHits = 0,
    this.memoryCacheMisses = 0,
    this.memoryCacheHitRate = 0.0,
    // Player
    this.playbackState = PlaybackState.idle,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.bufferedPosition = Duration.zero,
  });

  // -- Audio -----------------------------------------------------------------

  /// Audio codec name (e.g. "FLAC", "mp4a.40.2").
  final String? codec;

  /// Quality tier label (e.g. "Hi-Res Lossless", "Lossless").
  final String? qualityTier;

  /// Bit depth (e.g. 16, 24). `null` for lossy codecs.
  final int? bitDepth;

  /// Sample rate in Hz (e.g. 44100, 96000). `null` for lossy codecs.
  final int? sampleRate;

  // -- Stream ----------------------------------------------------------------

  /// Estimated bitrate in kbps.
  final int? bitrateKbps;

  /// How far ahead the buffer extends beyond the current position, in seconds.
  final double? bufferHealthSeconds;

  /// MIME type of the audio stream (e.g. "audio/flac", "audio/mp4").
  final String? mimeType;

  // -- Network ---------------------------------------------------------------

  /// The base URL of the server that served the current stream.
  final String? sourceServerUrl;

  /// The currently-active API instance URL.
  final String? apiInstanceUrl;

  /// Last recorded latency (ms) to the API server.
  final double? lastApiLatencyMs;

  // -- Cache -----------------------------------------------------------------

  /// Number of memory cache hits (search cache).
  final int memoryCacheHits;

  /// Number of memory cache misses (search cache).
  final int memoryCacheMisses;

  /// Memory cache hit rate (0.0 .. 1.0).
  final double memoryCacheHitRate;

  // -- Player ----------------------------------------------------------------

  /// Current playback state.
  final PlaybackState playbackState;

  /// Current playback position.
  final Duration position;

  /// Total track duration.
  final Duration duration;

  /// Buffered position.
  final Duration bufferedPosition;

  // -- Helpers ---------------------------------------------------------------

  /// Human-readable sample rate (e.g. "44.1 kHz", "96 kHz").
  String? get formattedSampleRate {
    if (sampleRate == null) return null;
    if (sampleRate! >= 1000) {
      final khz = sampleRate! / 1000;
      // Remove trailing zero for whole numbers (44.1 stays, 96.0 becomes 96).
      if (khz == khz.roundToDouble()) {
        return '${khz.round()} kHz';
      }
      return '${khz.toStringAsFixed(1)} kHz';
    }
    return '$sampleRate Hz';
  }

  /// Human-readable bit depth (e.g. "24-bit").
  String? get formattedBitDepth {
    if (bitDepth == null) return null;
    return '$bitDepth-bit';
  }

  /// Extract hostname from a full URL.
  static String? hostnameFrom(String? url) {
    if (url == null || url.isEmpty) return null;
    try {
      return Uri.parse(url).host;
    } catch (_) {
      return url;
    }
  }
}

// ---------------------------------------------------------------------------
// Provider
// ---------------------------------------------------------------------------

/// Provides a computed [AudioStats] snapshot from the current player state,
/// stream manifest, and server health data.
///
/// Player-driven fields (position, buffer, playback state) are reactive via
/// [playerStateProvider]. Widgets can use a periodic `setState` to refresh
/// non-reactive fields (cache stats, server health) without invalidating
/// this provider.
final statsProvider = Provider.autoDispose<AudioStats>((ref) {
  final playerState = ref.watch(playerStateProvider);
  final manifest = playerState.manifest;
  final failoverClient = ref.read(failoverClientProvider);
  final healthMap = failoverClient.healthMap;

  // Determine quality tier details.
  String? qualityLabel;
  int? estimatedBitrateKbps;

  if (manifest != null) {
    final tier = QualityTier.fromApiValue(manifest.qualityTier);
    qualityLabel = tier?.label ?? manifest.qualityTier;
    estimatedBitrateKbps = tier?.bitrateKbps;
  }

  // Buffer health: how many seconds of audio are buffered ahead.
  double? bufferHealthSeconds;
  if (playerState.bufferedPosition > playerState.position) {
    bufferHealthSeconds =
        (playerState.bufferedPosition - playerState.position).inMilliseconds /
        1000.0;
  }

  // Find the server that served the stream and get its latency.
  double? latencyMs;
  String? apiInstanceUrl;

  if (manifest?.serverUrl != null) {
    final health = healthMap[manifest!.serverUrl];
    latencyMs = health?.latencyMs;
    apiInstanceUrl = manifest.serverUrl;
  }

  // If we have no manifest server, pick the healthiest server as the
  // "active API instance".
  if (apiInstanceUrl == null && healthMap.isNotEmpty) {
    final sorted = healthMap.entries.toList()
      ..sort((a, b) => a.value.healthScore.compareTo(b.value.healthScore));
    apiInstanceUrl = sorted.first.key;
    latencyMs = sorted.first.value.latencyMs;
  }

  return AudioStats(
    // Audio
    codec: manifest?.codec,
    qualityTier: qualityLabel,
    bitDepth: manifest?.bitDepth,
    sampleRate: manifest?.sampleRate,
    // Stream
    bitrateKbps: estimatedBitrateKbps,
    bufferHealthSeconds: bufferHealthSeconds,
    mimeType: manifest?.mimeType,
    // Network
    sourceServerUrl: manifest?.serverUrl,
    apiInstanceUrl: apiInstanceUrl,
    lastApiLatencyMs: latencyMs,
    // Cache — we read from the search datasource's underlying cache.
    // Since MemoryCache stats are not directly exposed via a provider,
    // we leave defaults here. Widgets can augment with their own cache refs.
    memoryCacheHits: 0,
    memoryCacheMisses: 0,
    memoryCacheHitRate: 0.0,
    // Player
    playbackState: playerState.status,
    position: playerState.position,
    duration: playerState.duration,
    bufferedPosition: playerState.bufferedPosition,
  );
});

// ---------------------------------------------------------------------------
// Listening Stats Providers
// ---------------------------------------------------------------------------

/// Provider for the listening stats service.
final listeningStatsServiceProvider = Provider<ListeningStatsService>((ref) {
  final repository = ref.watch(listeningStatsRepositoryProvider);
  return ListeningStatsService(repository);
});

/// Provider for the overall listening stats.
///
/// This is a FutureProvider that fetches and caches stats.
final listeningStatsProvider = FutureProvider.autoDispose<ListeningStats>((
  ref,
) async {
  final service = ref.watch(listeningStatsServiceProvider);
  return service.getOverallStats();
});

/// Provider to manually refresh stats (invalidates cache).
final refreshListeningStatsProvider = Provider<void Function()>((ref) {
  return () {
    ref.read(listeningStatsServiceProvider).invalidateCache();
    ref.invalidate(listeningStatsProvider);
  };
});

/// Provider for clearing all listening stats.
final clearListeningStatsProvider = Provider<Future<void> Function()>((ref) {
  return () async {
    await ref.read(listeningStatsRepositoryProvider).clear();
    ref.read(listeningStatsServiceProvider).invalidateCache();
    ref.invalidate(listeningStatsProvider);
  };
});
