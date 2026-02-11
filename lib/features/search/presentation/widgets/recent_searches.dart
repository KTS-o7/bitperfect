import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:bitperfect/main.dart';

/// Provider for recent searches list.
final recentSearchesProvider = StateProvider<List<String>>((ref) {
  return ref.watch(preferencesServiceProvider).recentSearches;
});

/// Widget displaying recent search queries with tap-to-search and swipe-to-delete.
class RecentSearches extends ConsumerWidget {
  const RecentSearches({super.key, required this.onSearchTap});

  /// Called when a recent search item is tapped.
  final void Function(String query) onSearchTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final searches = ref.watch(recentSearchesProvider);
    final colorScheme = Theme.of(context).colorScheme;

    if (searches.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 8, 8),
          child: Row(
            children: [
              Text(
                'RECENT SEARCHES',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.2,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const Spacer(),
              TextButton(
                onPressed: () => _showClearConfirmation(context, ref),
                child: Text(
                  'Clear',
                  style: TextStyle(fontSize: 12, color: colorScheme.primary),
                ),
              ),
            ],
          ),
        ),

        // Search items
        ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: searches.length,
          itemBuilder: (context, index) {
            final query = searches[index];
            return Dismissible(
              key: Key('recent_search_$query'),
              direction: DismissDirection.endToStart,
              onDismissed: (_) => _removeSearch(ref, query),
              background: Container(
                alignment: Alignment.centerRight,
                padding: const EdgeInsets.only(right: 16),
                color: colorScheme.errorContainer,
                child: Icon(
                  Icons.delete_outline,
                  color: colorScheme.onErrorContainer,
                ),
              ),
              child: ListTile(
                leading: Icon(
                  Icons.history,
                  color: colorScheme.onSurfaceVariant,
                  size: 20,
                ),
                title: Text(
                  query,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: Icon(
                  Icons.north_west,
                  size: 16,
                  color: colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
                ),
                onTap: () => onSearchTap(query),
                dense: true,
              ),
            );
          },
        ),
      ],
    );
  }

  void _removeSearch(WidgetRef ref, String query) {
    ref.read(preferencesServiceProvider).removeRecentSearch(query);
    ref.invalidate(recentSearchesProvider);
  }

  void _clearAll(WidgetRef ref) {
    ref.read(preferencesServiceProvider).clearRecentSearches();
    ref.invalidate(recentSearchesProvider);
  }

  void _showClearConfirmation(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear recent searches?'),
        content: const Text('This will remove all your recent search history.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _clearAll(ref);
            },
            child: Text('Clear', style: TextStyle(color: colorScheme.error)),
          ),
        ],
      ),
    );
  }
}
