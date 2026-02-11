import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:bitperfect/features/library/presentation/history_providers.dart';
import 'package:bitperfect/features/player/presentation/audio_player_provider.dart';
import 'package:bitperfect/features/search/presentation/widgets/track_tile.dart';

/// Page displaying recently played tracks, most recent first.
class HistoryPage extends ConsumerWidget {
  const HistoryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(historyProvider);
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Recently Played'),
        centerTitle: true,
        actions: [
          if (entries.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.play_arrow_rounded),
              tooltip: 'Play All',
              onPressed: () {
                final tracks = entries.map((e) => e.track).toList();
                ref.read(queueProvider.notifier).playAll(tracks);
                final queue = ref.read(queueProvider);
                if (queue.isNotEmpty) {
                  ref
                      .read(playerStateProvider.notifier)
                      .playFromQueue(queue.first.queueId);
                }
              },
            ),
          if (entries.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.delete_sweep_outlined),
              tooltip: 'Clear History',
              onPressed: () async {
                final confirmed = await showDialog<bool>(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const Text('Clear History?'),
                    content: const Text(
                      'This will remove all your recently played tracks. This action cannot be undone.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text('Cancel'),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.pop(context, true),
                        child: const Text('Clear'),
                      ),
                    ],
                  ),
                );
                if (confirmed == true) {
                  ref.read(historyProvider.notifier).clear();
                }
              },
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.read(historyProvider.notifier).refresh(),
        child: entries.isEmpty
            ? ListView(
                // Use ListView for pull-to-refresh on empty state
                children: [
                  SizedBox(
                    height: MediaQuery.of(context).size.height * 0.6,
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.history_rounded,
                            size: 64,
                            color: colorScheme.onSurfaceVariant.withValues(
                              alpha: 0.4,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'No play history',
                            style: textTheme.titleMedium?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Tracks you play will appear here',
                            style: textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              )
            : ListView.builder(
                padding: const EdgeInsets.only(top: 4, bottom: 80),
                itemExtent: 64,
                itemCount: entries.length,
                itemBuilder: (context, index) {
                  final entry = entries[index];
                  return TrackTile(
                    track: entry.track,
                    onTap: () {
                      ref.read(playerStateProvider.notifier).play(entry.track);
                    },
                    trailing: _TimeAgo(playedAt: entry.playedAt),
                  );
                },
              ),
      ), // RefreshIndicator
    );
  }
}

class _TimeAgo extends StatefulWidget {
  const _TimeAgo({required this.playedAt});

  final DateTime playedAt;

  @override
  State<_TimeAgo> createState() => _TimeAgoState();
}

class _TimeAgoState extends State<_TimeAgo> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    // Refresh every minute to update "X minutes ago" labels
    _timer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final now = DateTime.now();
    final diff = now.difference(widget.playedAt);

    String label;
    if (diff.inMinutes < 1) {
      label = 'Now';
    } else if (diff.inMinutes < 60) {
      label = '${diff.inMinutes}m ago';
    } else if (diff.inHours < 24) {
      label = '${diff.inHours}h ago';
    } else if (diff.inDays < 7) {
      label = '${diff.inDays}d ago';
    } else {
      label = DateFormat.MMMd().format(widget.playedAt);
    }

    return Text(
      label,
      style: textTheme.labelSmall?.copyWith(
        color: colorScheme.onSurfaceVariant.withValues(alpha: 0.6),
      ),
    );
  }
}
