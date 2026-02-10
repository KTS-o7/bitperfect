import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:bitperfect/features/player/domain/playback_state.dart';
import 'package:bitperfect/features/stats/presentation/stats_providers.dart';

/// A "Stats for Nerds" page that displays detailed audio, stream, network,
/// and player diagnostics in a developer-friendly monospace layout.
class StatsPage extends ConsumerStatefulWidget {
  const StatsPage({super.key});

  @override
  ConsumerState<StatsPage> createState() => _StatsPageState();
}

class _StatsPageState extends ConsumerState<StatsPage> {
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    // Refresh the UI every 1s for cache/server stats that lack streams.
    // Player-driven stats (position, buffer, state) are already reactive via
    // ref.watch inside statsProvider, so we only need setState to re-read them.
    _refreshTimer = Timer.periodic(
      const Duration(milliseconds: 1000),
      (_) {
        if (mounted) {
          setState(() {});
        }
      },
    );
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final stats = ref.watch(statsProvider);
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Stats for Nerds'),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // -- Audio section --------------------------------------------------
          _SectionCard(
            title: 'Audio',
            icon: Icons.audiotrack_outlined,
            rows: [
              _StatRow(
                label: 'Codec',
                value: stats.codec ?? 'N/A',
              ),
              _StatRow(
                label: 'Quality Tier',
                value: stats.qualityTier ?? 'N/A',
              ),
              _StatRow(
                label: 'Bit Depth',
                value: stats.formattedBitDepth ?? 'N/A',
              ),
              _StatRow(
                label: 'Sample Rate',
                value: stats.formattedSampleRate ?? 'N/A',
              ),
            ],
          ),

          const SizedBox(height: 12),

          // -- Stream section -------------------------------------------------
          _SectionCard(
            title: 'Stream',
            icon: Icons.stream_outlined,
            rows: [
              _StatRow(
                label: 'Bitrate',
                value: stats.bitrateKbps != null
                    ? '${stats.bitrateKbps} kbps'
                    : 'Lossless (VBR)',
              ),
              _StatRow(
                label: 'Buffer Health',
                value: stats.bufferHealthSeconds != null
                    ? '${stats.bufferHealthSeconds!.toStringAsFixed(1)}s ahead'
                    : 'N/A',
              ),
              _StatRow(
                label: 'MIME Type',
                value: stats.mimeType ?? 'N/A',
              ),
            ],
          ),

          const SizedBox(height: 12),

          // -- Network section ------------------------------------------------
          _SectionCard(
            title: 'Network',
            icon: Icons.dns_outlined,
            rows: [
              _StatRow(
                label: 'Source Server',
                value: AudioStats.hostnameFrom(stats.sourceServerUrl) ?? 'N/A',
              ),
              _StatRow(
                label: 'API Instance',
                value: AudioStats.hostnameFrom(stats.apiInstanceUrl) ?? 'N/A',
              ),
              _StatRow(
                label: 'Last API Latency',
                value: stats.lastApiLatencyMs != null
                    ? '${stats.lastApiLatencyMs!.toStringAsFixed(0)} ms'
                    : 'N/A',
              ),
            ],
          ),

          const SizedBox(height: 12),

          // -- Cache section --------------------------------------------------
          _SectionCard(
            title: 'Cache',
            icon: Icons.memory_outlined,
            rows: [
              _StatRow(
                label: 'Memory Hits',
                value: '${stats.memoryCacheHits}',
              ),
              _StatRow(
                label: 'Memory Misses',
                value: '${stats.memoryCacheMisses}',
              ),
              _StatRow(
                label: 'Hit Rate',
                value: '${(stats.memoryCacheHitRate * 100).toStringAsFixed(1)}%',
              ),
            ],
          ),

          const SizedBox(height: 12),

          // -- Player section -------------------------------------------------
          _SectionCard(
            title: 'Player',
            icon: Icons.play_circle_outline,
            rows: [
              _StatRow(
                label: 'State',
                value: _playbackStateLabel(stats.playbackState),
              ),
              _StatRow(
                label: 'Position',
                value: _formatDuration(stats.position),
              ),
              _StatRow(
                label: 'Duration',
                value: _formatDuration(stats.duration),
              ),
              _StatRow(
                label: 'Buffered To',
                value: _formatDuration(stats.bufferedPosition),
              ),
            ],
          ),

          const SizedBox(height: 24),

          // Footer.
          Center(
            child: Text(
              'Auto-refreshes every 1s',
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 11,
                color: colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
              ),
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------

  String _playbackStateLabel(PlaybackState state) {
    switch (state) {
      case PlaybackState.idle:
        return 'Idle';
      case PlaybackState.loading:
        return 'Loading';
      case PlaybackState.buffering:
        return 'Buffering';
      case PlaybackState.playing:
        return 'Playing';
      case PlaybackState.paused:
        return 'Paused';
      case PlaybackState.error:
        return 'Error';
      case PlaybackState.completed:
        return 'Completed';
    }
  }

  String _formatDuration(Duration d) {
    final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    final millis =
        (d.inMilliseconds.remainder(1000) ~/ 10).toString().padLeft(2, '0');
    return '$minutes:$seconds.$millis';
  }
}

// =============================================================================
// Section card
// =============================================================================

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.icon,
    required this.rows,
  });

  final String title;
  final IconData icon;
  final List<_StatRow> rows;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section header.
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            child: Row(
              children: [
                Icon(icon, size: 16, color: colorScheme.primary),
                const SizedBox(width: 8),
                Text(
                  title.toUpperCase(),
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: colorScheme.primary,
                    letterSpacing: 1.5,
                  ),
                ),
              ],
            ),
          ),

          // Stat rows.
          ...rows,

          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

// =============================================================================
// Stat row
// =============================================================================

class _StatRow extends StatelessWidget {
  const _StatRow({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 12,
                color: colorScheme.onSurfaceVariant.withValues(alpha: 0.6),
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              value,
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: colorScheme.onSurface,
              ),
              textAlign: TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }
}
