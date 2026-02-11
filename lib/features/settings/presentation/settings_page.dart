import 'package:flutter/material.dart';
import 'dart:io';

import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:bitperfect/app.dart';
import 'package:bitperfect/core/constants/quality_tiers.dart';
import 'package:bitperfect/core/network/failover_client.dart';
import 'package:bitperfect/features/player/presentation/audio_player_provider.dart';
import 'package:bitperfect/features/settings/presentation/settings_providers.dart';
import 'package:bitperfect/features/stats/presentation/widgets/stats_section.dart';
import 'package:bitperfect/main.dart';

/// Application settings page with streaming quality, appearance, cache
/// management, and server health monitoring.
class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings'), centerTitle: true),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          // -- Streaming Quality -----------------------------------------------
          _SectionHeader(title: 'Streaming Quality'),
          _QualitySelector(ref: ref),
          _ForceQualityToggle(ref: ref),
          _WifiOnlyLosslessToggle(ref: ref),

          const SizedBox(height: 8),

          // -- Playback --------------------------------------------------------
          _SectionHeader(title: 'Playback'),
          _AutoplayToggle(ref: ref),
          _BufferDurationSlider(ref: ref),

          const SizedBox(height: 8),

          // -- Appearance ------------------------------------------------------
          _SectionHeader(title: 'Appearance'),
          _ThemeSelector(ref: ref),

          // -- Your Stats ----------------------------------------------------
          const StatsSection(),

          const SizedBox(height: 8),

          // -- Cache -----------------------------------------------------------
          _SectionHeader(title: 'Cache'),
          _CacheSection(ref: ref),

          const SizedBox(height: 8),

          // -- Server Health ---------------------------------------------------
          _SectionHeader(title: 'Server Health'),
          _ServerHealthSection(ref: ref),

          const SizedBox(height: 8),

          // -- About -----------------------------------------------------------
          _SectionHeader(title: 'About'),
          _AboutSection(),

          const SizedBox(height: 80), // Bottom padding for mini player.
        ],
      ),
    );
  }
}

// =============================================================================
// Section header
// =============================================================================

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Text(
        title.toUpperCase(),
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.2,
          color: colorScheme.primary,
        ),
      ),
    );
  }
}

// =============================================================================
// Quality selector
// =============================================================================

class _QualitySelector extends StatelessWidget {
  const _QualitySelector({required this.ref});

  final WidgetRef ref;

  @override
  Widget build(BuildContext context) {
    final currentQuality = ref.watch(qualityPreferenceProvider);
    final colorScheme = Theme.of(context).colorScheme;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DropdownButtonFormField<QualityTier>(
              initialValue: currentQuality,
              decoration: InputDecoration(
                labelText: 'Audio Quality',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
              ),
              items: QualityTier.values.map((tier) {
                return DropdownMenuItem<QualityTier>(
                  value: tier,
                  child: Text(tier.label),
                );
              }).toList(),
              onChanged: (tier) {
                if (tier != null) {
                  ref.read(qualityPreferenceProvider.notifier).state = tier;
                }
              },
            ),
            const SizedBox(height: 12),
            // Show description of the currently selected tier.
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerHigh.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    currentQuality.description,
                    style: TextStyle(
                      fontSize: 13,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  if (currentQuality.isLossless) ...[
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(
                          Icons.verified_outlined,
                          size: 14,
                          color: colorScheme.tertiary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Lossless audio — bit-perfect playback',
                          style: TextStyle(
                            fontSize: 12,
                            color: colorScheme.tertiary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// Theme selector
// =============================================================================

class _ThemeSelector extends StatelessWidget {
  const _ThemeSelector({required this.ref});

  final WidgetRef ref;

  @override
  Widget build(BuildContext context) {
    final currentTheme = ref.watch(themeModeProvider);

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Theme', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<ThemeMode>(
                segments: const [
                  ButtonSegment<ThemeMode>(
                    value: ThemeMode.dark,
                    icon: Icon(Icons.dark_mode_outlined),
                    label: Text('Dark'),
                  ),
                  ButtonSegment<ThemeMode>(
                    value: ThemeMode.light,
                    icon: Icon(Icons.light_mode_outlined),
                    label: Text('Light'),
                  ),
                  ButtonSegment<ThemeMode>(
                    value: ThemeMode.system,
                    icon: Icon(Icons.settings_brightness_outlined),
                    label: Text('System'),
                  ),
                ],
                selected: {currentTheme},
                onSelectionChanged: (Set<ThemeMode> selection) {
                  ref.read(themeModeProvider.notifier).state = selection.first;
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// Cache section
// =============================================================================

class _CacheSection extends StatelessWidget {
  const _CacheSection({required this.ref});

  final WidgetRef ref;

  @override
  Widget build(BuildContext context) {
    final cacheSizesAsync = ref.watch(cacheSizeProvider);
    final colorScheme = Theme.of(context).colorScheme;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Cache size display.
            cacheSizesAsync.when(
              data: (cacheSizes) => Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Cache Size',
                        style: TextStyle(
                          fontSize: 14,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      Text(
                        cacheSizes.formattedTempCache,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: cacheSizes.tempCacheMB > 100
                              ? colorScheme.error
                              : colorScheme.onSurface,
                        ),
                      ),
                    ],
                  ),
                  if (cacheSizes.tempCacheMB > 50) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: colorScheme.errorContainer.withValues(
                          alpha: 0.3,
                        ),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.warning_amber_rounded,
                            size: 16,
                            color: colorScheme.error,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Cache is large. Consider clearing to free space.',
                              style: TextStyle(
                                fontSize: 12,
                                color: colorScheme.onErrorContainer,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
              loading: () => Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Cache Size',
                    style: TextStyle(
                      fontSize: 14,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ],
              ),
              error: (_, _) => Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Cache Size',
                    style: TextStyle(
                      fontSize: 14,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  Text(
                    'Unknown',
                    style: TextStyle(
                      fontSize: 14,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),
            const Divider(height: 1),
            const SizedBox(height: 12),

            // Cache action buttons.
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _clearImageCache(context),
                  icon: const Icon(Icons.image_outlined, size: 18),
                  label: const Text('Clear Images'),
                ),
                FilledButton.tonalIcon(
                  onPressed: () async {
                    await _clearAllCaches(context);
                    // Refresh the cache size
                    ref.invalidate(cacheSizeProvider);
                  },
                  icon: const Icon(Icons.delete_sweep_outlined, size: 18),
                  label: const Text('Clear All Cache'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _clearImageCache(BuildContext context) async {
    await DefaultCacheManager().emptyCache();
    if (context.mounted) {
      _showSnackBar(context, 'Image cache cleared');
    }
  }

  Future<void> _clearAllCaches(BuildContext context) async {
    // Clear image cache
    await DefaultCacheManager().emptyCache();

    // Clear app cache directory (includes ExoPlayer cache)
    try {
      final cacheDir = await getTemporaryDirectory();
      if (cacheDir.existsSync()) {
        await _deleteDirectoryContents(cacheDir);
      }
    } catch (e) {
      debugPrint('[BitPerfect] Error clearing cache dir: $e');
    }

    if (context.mounted) {
      _showSnackBar(context, 'All caches cleared');
    }
  }

  Future<void> _deleteDirectoryContents(Directory dir) async {
    if (dir.existsSync()) {
      await for (final entity in dir.list(recursive: false)) {
        try {
          if (entity is File) {
            await entity.delete();
          } else if (entity is Directory) {
            await entity.delete(recursive: true);
          }
        } catch (e) {
          // Files may be in use by the player - this is expected
          debugPrint('[BitPerfect] Skipped file during cache clear: $e');
        }
      }
    }
  }

  void _showSnackBar(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }
}

// =============================================================================
// Server health section
// =============================================================================

class _ServerHealthSection extends StatelessWidget {
  const _ServerHealthSection({required this.ref});

  final WidgetRef ref;

  @override
  Widget build(BuildContext context) {
    final healthMap = ref.watch(serverHealthProvider);
    final colorScheme = Theme.of(context).colorScheme;

    if (healthMap.isEmpty) {
      return Card(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            'No server data available yet.',
            style: TextStyle(fontSize: 14, color: colorScheme.onSurfaceVariant),
          ),
        ),
      );
    }

    // Sort servers by health score (best first).
    final sortedEntries = healthMap.entries.toList()
      ..sort((a, b) => a.value.healthScore.compareTo(b.value.healthScore));

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Column(
        children: [
          for (int i = 0; i < sortedEntries.length; i++) ...[
            if (i > 0) const Divider(height: 1, indent: 16, endIndent: 16),
            _ServerHealthTile(health: sortedEntries[i].value),
          ],
        ],
      ),
    );
  }
}

class _ServerHealthTile extends StatelessWidget {
  const _ServerHealthTile({required this.health});

  final ServerHealth health;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    // Determine status color.
    final Color statusColor;
    final String statusLabel;

    if (health.isRateLimited && !health.isRateLimitExpired) {
      statusColor = Colors.red;
      statusLabel = 'Rate Limited';
    } else if (health.consecutiveFailures >= 3) {
      statusColor = Colors.red;
      statusLabel = 'Down';
    } else if (health.consecutiveFailures >= 1) {
      statusColor = Colors.orange;
      statusLabel = 'Degraded';
    } else {
      statusColor = Colors.green;
      statusLabel = 'Healthy';
    }

    // Extract hostname.
    String hostname;
    try {
      hostname = Uri.parse(health.url).host;
    } catch (e) {
      debugPrint('[BitPerfect] Failed to parse server URL: $e');
      hostname = health.url;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          // Status dot.
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: statusColor,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: statusColor.withValues(alpha: 0.4),
                  blurRadius: 4,
                  spreadRadius: 1,
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),

          // Server info.
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hostname,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  statusLabel,
                  style: TextStyle(
                    fontSize: 11,
                    color: statusColor.withValues(alpha: 0.8),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),

          // Stats.
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                health.latencyMs > 0
                    ? '${health.latencyMs.toStringAsFixed(0)} ms'
                    : '-- ms',
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 12,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 2),
              if (health.consecutiveFailures > 0)
                Text(
                  '${health.consecutiveFailures} failures',
                  style: TextStyle(
                    fontSize: 11,
                    color: colorScheme.error.withValues(alpha: 0.7),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// Autoplay toggle
// =============================================================================

class _AutoplayToggle extends StatelessWidget {
  const _AutoplayToggle({required this.ref});

  final WidgetRef ref;

  @override
  Widget build(BuildContext context) {
    final enabled = ref.watch(autoplayEnabledProvider);
    final colorScheme = Theme.of(context).colorScheme;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: SwitchListTile(
        title: const Text('Auto-Play Recommendations'),
        subtitle: Text(
          'When the queue ends, automatically play similar tracks',
          style: TextStyle(fontSize: 13, color: colorScheme.onSurfaceVariant),
        ),
        value: enabled,
        onChanged: (value) {
          ref.read(autoplayEnabledProvider.notifier).state = value;
        },
      ),
    );
  }
}

// =============================================================================
// Force quality toggle
// =============================================================================

class _ForceQualityToggle extends StatelessWidget {
  const _ForceQualityToggle({required this.ref});

  final WidgetRef ref;

  @override
  Widget build(BuildContext context) {
    final forceQuality = ref.watch(forceQualityProvider);
    final colorScheme = Theme.of(context).colorScheme;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: SwitchListTile(
        title: const Text('Force Selected Quality'),
        subtitle: Text(
          forceQuality
              ? 'Playback will fail if quality is unavailable'
              : 'Auto-fallback to lower quality if unavailable',
          style: TextStyle(
            fontSize: 13,
            color: forceQuality
                ? colorScheme.error
                : colorScheme.onSurfaceVariant,
          ),
        ),
        value: forceQuality,
        onChanged: (value) {
          ref.read(forceQualityProvider.notifier).state = value;
          ref.read(preferencesServiceProvider).setForceQuality(value);
        },
        secondary: Icon(
          forceQuality ? Icons.lock : Icons.lock_open,
          color: forceQuality
              ? colorScheme.error
              : colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

// =============================================================================
// WiFi-only lossless toggle
// =============================================================================

class _WifiOnlyLosslessToggle extends StatelessWidget {
  const _WifiOnlyLosslessToggle({required this.ref});

  final WidgetRef ref;

  @override
  Widget build(BuildContext context) {
    final wifiOnly = ref.watch(wifiOnlyLosslessProvider);
    final colorScheme = Theme.of(context).colorScheme;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: SwitchListTile(
        title: const Text('WiFi Only for Lossless'),
        subtitle: Text(
          wifiOnly
              ? 'Lossless streams only on WiFi, High quality on mobile data'
              : 'Stream at selected quality on any connection',
          style: TextStyle(fontSize: 13, color: colorScheme.onSurfaceVariant),
        ),
        value: wifiOnly,
        onChanged: (value) {
          ref.read(wifiOnlyLosslessProvider.notifier).state = value;
          ref.read(preferencesServiceProvider).setWifiOnlyLossless(value);
        },
        secondary: Icon(
          wifiOnly ? Icons.wifi : Icons.signal_cellular_alt,
          color: colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

// =============================================================================
// Buffer duration slider
// =============================================================================

class _BufferDurationSlider extends StatelessWidget {
  const _BufferDurationSlider({required this.ref});

  final WidgetRef ref;

  @override
  Widget build(BuildContext context) {
    final bufferSeconds = ref.watch(bufferDurationProvider);
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Buffer Duration', style: textTheme.titleSmall),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${bufferSeconds}s',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: colorScheme.onPrimaryContainer,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'How much audio to load before playback starts',
              style: TextStyle(
                fontSize: 13,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Text(
                  '5s',
                  style: TextStyle(
                    fontSize: 12,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                Expanded(
                  child: Slider(
                    value: bufferSeconds.toDouble(),
                    min: 5,
                    max: 120,
                    divisions: 23, // (120-5)/5 = 23 steps of 5 seconds
                    label: '${bufferSeconds}s',
                    onChanged: (value) {
                      final seconds =
                          (value / 5).round() * 5; // Snap to 5s increments
                      ref.read(bufferDurationProvider.notifier).state = seconds;
                    },
                    onChangeEnd: (value) {
                      final seconds = (value / 5).round() * 5;
                      ref
                          .read(preferencesServiceProvider)
                          .setBufferDurationSeconds(seconds);
                    },
                  ),
                ),
                Text(
                  '120s',
                  style: TextStyle(
                    fontSize: 12,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            // Presets row
            Wrap(
              spacing: 8,
              children: [
                _BufferPresetChip(
                  label: 'Fast Start',
                  seconds: 5,
                  currentSeconds: bufferSeconds,
                  ref: ref,
                ),
                _BufferPresetChip(
                  label: 'Balanced',
                  seconds: 30,
                  currentSeconds: bufferSeconds,
                  ref: ref,
                ),
                _BufferPresetChip(
                  label: 'Smooth',
                  seconds: 60,
                  currentSeconds: bufferSeconds,
                  ref: ref,
                ),
                _BufferPresetChip(
                  label: 'Max Buffer',
                  seconds: 120,
                  currentSeconds: bufferSeconds,
                  ref: ref,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerHigh.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.info_outline,
                    size: 16,
                    color: colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      bufferSeconds <= 10
                          ? 'Faster start, may rebuffer on slow connections'
                          : bufferSeconds <= 30
                          ? 'Good balance for most connections'
                          : bufferSeconds <= 60
                          ? 'Smooth playback, longer initial wait'
                          : 'Maximum buffer, best for unstable connections',
                      style: TextStyle(
                        fontSize: 12,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            // Restart notice
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colorScheme.tertiaryContainer.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.restart_alt_rounded,
                    size: 16,
                    color: colorScheme.tertiary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Changes take effect after restarting the app',
                      style: TextStyle(
                        fontSize: 12,
                        color: colorScheme.onTertiaryContainer,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BufferPresetChip extends StatelessWidget {
  const _BufferPresetChip({
    required this.label,
    required this.seconds,
    required this.currentSeconds,
    required this.ref,
  });

  final String label;
  final int seconds;
  final int currentSeconds;
  final WidgetRef ref;

  @override
  Widget build(BuildContext context) {
    final isSelected = currentSeconds == seconds;
    final colorScheme = Theme.of(context).colorScheme;

    return FilterChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (_) {
        ref.read(bufferDurationProvider.notifier).state = seconds;
        ref.read(preferencesServiceProvider).setBufferDurationSeconds(seconds);
      },
      selectedColor: colorScheme.primaryContainer,
      checkmarkColor: colorScheme.onPrimaryContainer,
    );
  }
}

// =============================================================================
// About section
// =============================================================================

class _AboutSection extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Column(
        children: [
          ListTile(
            leading: Icon(Icons.info_outline, color: colorScheme.primary),
            title: const Text('BitPerfect'),
            subtitle: const Text('Version 1.0.0'),
          ),
          const Divider(height: 1, indent: 16, endIndent: 16),
          ListTile(
            leading: Icon(Icons.analytics_outlined, color: colorScheme.primary),
            title: const Text('Stats for Nerds'),
            subtitle: const Text('Detailed audio & network diagnostics'),
            trailing: Icon(
              Icons.chevron_right,
              color: colorScheme.onSurfaceVariant,
            ),
            onTap: () => context.push('/stats'),
          ),
          const Divider(height: 1, indent: 16, endIndent: 16),
          ListTile(
            leading: Icon(Icons.download_rounded, color: colorScheme.primary),
            title: const Text('Downloads'),
            subtitle: const Text('Manage offline tracks'),
            trailing: Icon(
              Icons.chevron_right,
              color: colorScheme.onSurfaceVariant,
            ),
            onTap: () => context.push('/downloads'),
          ),
          const Divider(height: 1, indent: 16, endIndent: 16),
          ListTile(
            leading: Icon(Icons.code_outlined, color: colorScheme.primary),
            title: const Text('Open Source Licenses'),
            subtitle: const Text('Third-party library attributions'),
            trailing: Icon(
              Icons.chevron_right,
              color: colorScheme.onSurfaceVariant,
            ),
            onTap: () {
              showLicensePage(
                context: context,
                applicationName: 'BitPerfect',
                applicationVersion: '1.0.0',
              );
            },
          ),
        ],
      ),
    );
  }
}
