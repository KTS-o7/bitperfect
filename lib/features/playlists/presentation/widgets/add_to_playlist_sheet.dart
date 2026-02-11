import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:bitperfect/features/playlists/data/playlist.dart';
import 'package:bitperfect/features/playlists/presentation/playlist_providers.dart';
import 'package:bitperfect/features/playlists/presentation/widgets/create_playlist_dialog.dart';
import 'package:bitperfect/features/search/domain/track.dart';

/// Bottom sheet for adding a track to one or more playlists.
class AddToPlaylistSheet extends ConsumerWidget {
  const AddToPlaylistSheet({super.key, required this.track});

  final Track track;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playlistsAsync = ref.watch(playlistNotifierProvider);
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text(
              'Add to playlist',
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),

          // Create new playlist button
          ListTile(
            leading: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                Icons.add_rounded,
                color: colorScheme.onPrimaryContainer,
              ),
            ),
            title: const Text('Create new playlist'),
            onTap: () => _createNewPlaylist(context, ref),
          ),

          const Divider(),

          // Existing playlists
          playlistsAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (_, _) => Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'Failed to load playlists',
                style: TextStyle(color: colorScheme.error),
              ),
            ),
            data: (playlists) {
              if (playlists.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.all(24),
                  child: Center(
                    child: Text(
                      'No playlists yet',
                      style: textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                );
              }

              return ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.4,
                ),
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: playlists.length,
                  itemBuilder: (context, index) {
                    final playlist = playlists[index];
                    final alreadyInPlaylist = playlist.containsTrack(track.id);

                    return _PlaylistOption(
                      playlist: playlist,
                      alreadyAdded: alreadyInPlaylist,
                      onTap: () => _addToPlaylist(context, ref, playlist),
                    );
                  },
                ),
              );
            },
          ),

          const SizedBox(height: 8),
        ],
      ),
    );
  }

  void _createNewPlaylist(BuildContext context, WidgetRef ref) {
    Navigator.pop(context);

    showDialog(
      context: context,
      builder: (_) => CreatePlaylistDialog(
        onCreated: (name) async {
          final playlist = await ref
              .read(playlistNotifierProvider.notifier)
              .create(name);
          await ref
              .read(playlistNotifierProvider.notifier)
              .addTrack(playlist.id, track);

          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Added to "$name"'),
                behavior: SnackBarBehavior.floating,
              ),
            );
          }
        },
      ),
    );
  }

  Future<void> _addToPlaylist(
    BuildContext context,
    WidgetRef ref,
    Playlist playlist,
  ) async {
    final alreadyInPlaylist = playlist.containsTrack(track.id);
    final messenger = ScaffoldMessenger.of(context);
    Navigator.pop(context);

    if (alreadyInPlaylist) {
      // Remove from playlist
      final success = await ref
          .read(playlistNotifierProvider.notifier)
          .removeTrack(playlist.id, track.id);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            success
                ? 'Removed from "${playlist.name}"'
                : 'Failed to remove from playlist',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } else {
      // Add to playlist
      final success = await ref
          .read(playlistNotifierProvider.notifier)
          .addTrack(playlist.id, track);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            success
                ? 'Added to "${playlist.name}"'
                : 'Failed to add to playlist',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }
}

class _PlaylistOption extends StatelessWidget {
  const _PlaylistOption({
    required this.playlist,
    required this.alreadyAdded,
    required this.onTap,
  });

  final Playlist playlist;
  final bool alreadyAdded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return ListTile(
      onTap: onTap,
      leading: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(
          Icons.queue_music_rounded,
          color: colorScheme.onSurfaceVariant,
        ),
      ),
      title: Text(playlist.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        '${playlist.trackCount} ${playlist.trackCount == 1 ? 'track' : 'tracks'}',
        style: textTheme.bodySmall?.copyWith(
          color: colorScheme.onSurfaceVariant,
        ),
      ),
      trailing: alreadyAdded
          ? Icon(Icons.check_circle_rounded, color: colorScheme.primary)
          : Icon(
              Icons.add_circle_outline_rounded,
              color: colorScheme.onSurfaceVariant,
            ),
    );
  }
}

/// Helper function to show the add to playlist sheet.
void showAddToPlaylistSheet(BuildContext context, Track track) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (_) => AddToPlaylistSheet(track: track),
  );
}
