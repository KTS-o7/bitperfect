import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:bitperfect/features/stats/domain/listening_stats.dart';
import 'package:bitperfect/features/stats/presentation/stats_providers.dart';

/// A section displaying listening statistics for the settings page.
class StatsSection extends ConsumerWidget {
  const StatsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statsAsync = ref.watch(listeningStatsProvider);

    return statsAsync.when(
      loading: () => const _StatsSectionSkeleton(),
      error: (error, _) => _StatsError(error: error.toString()),
      data: (stats) => _StatsContent(stats: stats),
    );
  }
}

class _StatsContent extends ConsumerWidget {
  const _StatsContent({required this.stats});

  final ListeningStats stats;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Section header
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 12),
          child: Text(
            'YOUR STATS',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.2,
              color: colorScheme.primary,
            ),
          ),
        ),

        // Summary stats
        _SummaryCard(stats: stats),

        const SizedBox(height: 12),

        // Week comparison
        _WeekComparisonCard(stats: stats),

        const SizedBox(height: 12),

        // Top artists
        if (stats.topArtists.isNotEmpty) ...[
          _TopListCard(
            title: 'Top Artists',
            items: stats.topArtists
                .take(3)
                .map(
                  (a) =>
                      _TopItem(title: a.name, subtitle: '${a.playCount} plays'),
                )
                .toList(),
            onSeeAll: stats.topArtists.length > 3
                ? () => _showFullList(context, 'Top Artists', stats.topArtists)
                : null,
          ),
          const SizedBox(height: 12),
        ],

        // Top tracks
        if (stats.topTracks.isNotEmpty) ...[
          _TopListCard(
            title: 'Top Tracks',
            items: stats.topTracks
                .take(3)
                .map(
                  (t) => _TopItem(
                    title: t.title,
                    subtitle: '${t.playCount} plays',
                  ),
                )
                .toList(),
            onSeeAll: stats.topTracks.length > 3
                ? () => _showFullList(context, 'Top Tracks', stats.topTracks)
                : null,
          ),
          const SizedBox(height: 12),
        ],

        // Listening patterns
        _ListeningPatternsCard(stats: stats),

        const SizedBox(height: 12),

        // Clear stats button
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: OutlinedButton.icon(
            onPressed: () => _confirmClearStats(context, ref),
            icon: Icon(Icons.delete_outline, color: colorScheme.error),
            label: Text(
              'Clear All Stats',
              style: TextStyle(color: colorScheme.error),
            ),
            style: OutlinedButton.styleFrom(
              side: BorderSide(color: colorScheme.error.withValues(alpha: 0.5)),
            ),
          ),
        ),
      ],
    );
  }

  void _showFullList(BuildContext context, String title, List<dynamic> items) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.6,
        minChildSize: 0.3,
        maxChildSize: 0.9,
        expand: false,
        builder: (context, scrollController) {
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Text(title, style: Theme.of(context).textTheme.titleLarge),
                    const Spacer(),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView.builder(
                  controller: scrollController,
                  itemCount: items.length,
                  itemBuilder: (context, index) {
                    final item = items[index];
                    String title;
                    String subtitle;

                    if (item is ArtistStat) {
                      title = item.name;
                      subtitle =
                          '${item.playCount} plays · ${_formatDuration(item.listenTime)}';
                    } else if (item is TrackStat) {
                      title = item.title;
                      subtitle =
                          '${item.playCount} plays · ${_formatDuration(item.listenTime)}';
                    } else {
                      return const SizedBox();
                    }

                    return ListTile(
                      leading: CircleAvatar(child: Text('${index + 1}')),
                      title: Text(title),
                      subtitle: Text(subtitle),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _confirmClearStats(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear All Stats?'),
        content: const Text(
          'This will permanently delete all your listening history and statistics. '
          'This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(
              'Clear',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      await ref.read(clearListeningStatsProvider)();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Listening stats cleared')),
        );
      }
    }
  }

  String _formatDuration(Duration d) {
    if (d.inHours > 0) {
      return '${d.inHours}h ${d.inMinutes.remainder(60)}m';
    }
    return '${d.inMinutes}m';
  }
}

// =============================================================================
// Summary Card
// =============================================================================

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.stats});

  final ListeningStats stats;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _StatItem(
                icon: Icons.headphones,
                value: _formatTotalTime(stats.totalListeningTime),
                label: 'Total Time',
              ),
              _StatItem(
                icon: Icons.music_note,
                value: _formatNumber(stats.totalTracksPlayed),
                label: 'Tracks Played',
              ),
              _StatItem(
                icon: Icons.local_fire_department,
                value: '${stats.currentStreakDays}',
                label: 'Day Streak',
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _formatTotalTime(Duration d) {
    if (d.inHours >= 24) {
      final days = d.inDays;
      final hours = d.inHours.remainder(24);
      return '${days}d ${hours}h';
    }
    if (d.inHours > 0) {
      return '${d.inHours}h ${d.inMinutes.remainder(60)}m';
    }
    return '${d.inMinutes}m';
  }

  String _formatNumber(int n) {
    if (n >= 1000) {
      return '${(n / 1000).toStringAsFixed(1)}k';
    }
    return n.toString();
  }
}

class _StatItem extends StatelessWidget {
  const _StatItem({
    required this.icon,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Column(
      children: [
        Icon(icon, color: colorScheme.primary, size: 20),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        Text(
          label,
          style: TextStyle(fontSize: 11, color: colorScheme.onSurfaceVariant),
        ),
      ],
    );
  }
}

// =============================================================================
// Week Comparison Card
// =============================================================================

class _WeekComparisonCard extends StatelessWidget {
  const _WeekComparisonCard({required this.stats});

  final ListeningStats stats;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isUp = stats.isUpFromLastWeek;
    final delta = stats.weekOverWeekDelta.abs();

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'This Week',
                style: TextStyle(
                  fontSize: 13,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const Spacer(),
              if (delta.inMinutes > 0) ...[
                Icon(
                  isUp ? Icons.arrow_upward : Icons.arrow_downward,
                  size: 14,
                  color: isUp ? Colors.green : Colors.red,
                ),
                const SizedBox(width: 4),
                Text(
                  '${_formatDelta(delta)} vs last',
                  style: TextStyle(
                    fontSize: 12,
                    color: isUp ? Colors.green : Colors.red,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          Text(
            _formatDuration(stats.thisWeekTime),
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          // Progress bar
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: _calculateProgress(),
              minHeight: 6,
              backgroundColor: colorScheme.surfaceContainerLow,
              valueColor: AlwaysStoppedAnimation(colorScheme.primary),
            ),
          ),
        ],
      ),
    );
  }

  double _calculateProgress() {
    // Compare to last week as 100%
    if (stats.lastWeekTime.inSeconds == 0) return 0;
    final ratio = stats.thisWeekTime.inSeconds / stats.lastWeekTime.inSeconds;
    return ratio.clamp(0.0, 1.0);
  }

  String _formatDuration(Duration d) {
    if (d.inHours > 0) {
      return '${d.inHours}h ${d.inMinutes.remainder(60)}m';
    }
    return '${d.inMinutes}m';
  }

  String _formatDelta(Duration d) {
    if (d.inHours > 0) {
      return '${d.inHours}h ${d.inMinutes.remainder(60)}m';
    }
    return '${d.inMinutes}m';
  }
}

// =============================================================================
// Top List Card
// =============================================================================

class _TopItem {
  const _TopItem({required this.title, required this.subtitle});
  final String title;
  final String subtitle;
}

class _TopListCard extends StatelessWidget {
  const _TopListCard({required this.title, required this.items, this.onSeeAll});

  final String title;
  final List<_TopItem> items;
  final VoidCallback? onSeeAll;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 0),
            child: Row(
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: colorScheme.onSurface,
                  ),
                ),
                const Spacer(),
                if (onSeeAll != null)
                  TextButton(onPressed: onSeeAll, child: const Text('See all')),
              ],
            ),
          ),
          // Items
          ...items.asMap().entries.map((entry) {
            final index = entry.key;
            final item = entry.value;
            return ListTile(
              dense: true,
              leading: CircleAvatar(
                radius: 14,
                backgroundColor: colorScheme.primary.withValues(alpha: 0.2),
                child: Text(
                  '${index + 1}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: colorScheme.primary,
                  ),
                ),
              ),
              title: Text(
                item.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 14),
              ),
              trailing: Text(
                item.subtitle,
                style: TextStyle(
                  fontSize: 12,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            );
          }),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

// =============================================================================
// Listening Patterns Card
// =============================================================================

class _ListeningPatternsCard extends StatelessWidget {
  const _ListeningPatternsCard({required this.stats});

  final ListeningStats stats;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    final peakHour = stats.peakHour;
    final peakWeekday = stats.peakWeekday;

    if (peakHour == null && peakWeekday == null) {
      return const SizedBox.shrink();
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'When You Listen',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 12),
          if (peakHour != null)
            _PatternRow(
              icon: Icons.schedule,
              label: 'Peak listening',
              value: _formatHourRange(peakHour),
            ),
          if (peakWeekday != null) ...[
            const SizedBox(height: 8),
            _PatternRow(
              icon: Icons.calendar_today,
              label: 'Most active',
              value: _weekdayName(peakWeekday),
            ),
          ],
        ],
      ),
    );
  }

  String _formatHourRange(int hour) {
    final endHour = (hour + 2) % 24;
    return '${_formatHour(hour)}-${_formatHour(endHour)}';
  }

  String _formatHour(int hour) {
    if (hour == 0) return '12am';
    if (hour == 12) return '12pm';
    if (hour < 12) return '${hour}am';
    return '${hour - 12}pm';
  }

  String _weekdayName(int weekday) {
    const names = [
      '',
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];
    return names[weekday];
  }
}

class _PatternRow extends StatelessWidget {
  const _PatternRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Row(
      children: [
        Icon(icon, size: 16, color: colorScheme.onSurfaceVariant),
        const SizedBox(width: 8),
        Text(
          label,
          style: TextStyle(fontSize: 13, color: colorScheme.onSurfaceVariant),
        ),
        const Spacer(),
        Text(
          value,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}

// =============================================================================
// Loading skeleton
// =============================================================================

class _StatsSectionSkeleton extends StatelessWidget {
  const _StatsSectionSkeleton();

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 12),
          child: Text(
            'YOUR STATS',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.2,
              color: colorScheme.primary,
            ),
          ),
        ),
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          height: 100,
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Center(child: CircularProgressIndicator.adaptive()),
        ),
      ],
    );
  }
}

// =============================================================================
// Error state
// =============================================================================

class _StatsError extends StatelessWidget {
  const _StatsError({required this.error});

  final String error;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colorScheme.errorContainer.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline, color: colorScheme.error),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Failed to load stats',
              style: TextStyle(color: colorScheme.error),
            ),
          ),
        ],
      ),
    );
  }
}
