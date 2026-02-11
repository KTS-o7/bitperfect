import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:bitperfect/core/constants/app_defaults.dart';
import 'package:bitperfect/features/downloads/presentation/downloads_providers.dart';
import 'package:bitperfect/features/player/presentation/audio_player_provider.dart';
import 'package:bitperfect/features/playlists/presentation/widgets/add_to_playlist_sheet.dart';
import 'package:bitperfect/features/search/domain/track.dart';
import 'package:bitperfect/main.dart';
import 'package:bitperfect/shared/widgets/loading_shimmer.dart';
import 'search_providers.dart';
import 'widgets/track_tile.dart';
import 'widgets/album_tile.dart';
import 'widgets/artist_tile.dart';
import 'widgets/recent_searches.dart';

/// The main search page of the BitPerfect app.
///
/// Renders an AppBar with a search input, a three-tab bar (Tracks, Albums,
/// Artists), and scrollable result lists with infinite-scroll pagination.
class SearchPage extends ConsumerStatefulWidget {
  const SearchPage({super.key});

  @override
  ConsumerState<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends ConsumerState<SearchPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  late final TextEditingController _textController;
  late final FocusNode _focusNode;

  @override
  void initState() {
    super.initState();
    // Initialize tab controller with preserved tab index
    final savedTabIndex = ref.read(searchTabProvider);
    _tabController = TabController(
      length: 3,
      vsync: this,
      initialIndex: savedTabIndex.clamp(0, 2),
    );
    _textController = TextEditingController();
    _focusNode = FocusNode();

    _tabController.addListener(() {
      if (!_tabController.indexIsChanging) {
        ref.read(searchTabProvider.notifier).state = _tabController.index;
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _textController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _submitSearch() {
    final query = _textController.text.trim();
    ref.read(searchQueryProvider.notifier).state = query;
    if (query.isNotEmpty) {
      ref.read(searchStateProvider.notifier).search(query);
      // Save to recent searches
      ref.read(preferencesServiceProvider).addRecentSearch(query);
      ref.invalidate(recentSearchesProvider);
      _focusNode.unfocus();
    }
  }

  void _searchFromRecent(String query) {
    _textController.text = query;
    _submitSearch();
  }

  void _clearSearch() {
    _textController.clear();
    ref.read(searchQueryProvider.notifier).state = '';
    ref.read(searchStateProvider.notifier).clear();
    _focusNode.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final searchState = ref.watch(searchStateProvider);
    final query = ref.watch(searchQueryProvider);
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: TextField(
            controller: _textController,
            focusNode: _focusNode,
            onSubmitted: (_) => _submitSearch(),
            style: textTheme.bodyLarge,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Search tracks, albums, artists...',
              hintStyle: textTheme.bodyLarge?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
              prefixIcon: Icon(
                Icons.search,
                color: colorScheme.onSurfaceVariant,
              ),
              suffixIcon: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (query.isNotEmpty)
                    IconButton(
                      icon: Icon(
                        Icons.close,
                        color: colorScheme.onSurfaceVariant,
                      ),
                      onPressed: _clearSearch,
                    ),
                  IconButton(
                    icon: Icon(
                      Icons.arrow_forward_rounded,
                      color: colorScheme.primary,
                    ),
                    onPressed: _submitSearch,
                  ),
                ],
              ),
              filled: true,
              fillColor: colorScheme.surfaceContainerHigh,
              contentPadding: const EdgeInsets.symmetric(vertical: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(28),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(28),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(28),
                borderSide: BorderSide(color: colorScheme.primary, width: 1.5),
              ),
            ),
          ),
        ),
        bottom: TabBar(
          controller: _tabController,
          labelColor: colorScheme.primary,
          unselectedLabelColor: colorScheme.onSurfaceVariant,
          indicatorColor: colorScheme.primary,
          labelStyle: textTheme.titleSmall,
          unselectedLabelStyle: textTheme.bodyMedium,
          dividerHeight: 0.5,
          dividerColor: colorScheme.outlineVariant,
          tabs: const [
            Tab(text: 'Tracks'),
            Tab(text: 'Albums'),
            Tab(text: 'Artists'),
          ],
        ),
      ),
      body: query.isEmpty
          ? _EmptyStateWithRecents(
              colorScheme: colorScheme,
              textTheme: textTheme,
              onSearchTap: _searchFromRecent,
            )
          : TabBarView(
              controller: _tabController,
              children: [
                _TrackResultList(searchState: searchState),
                _AlbumResultList(searchState: searchState),
                _ArtistResultList(searchState: searchState),
              ],
            ),
    );
  }
}

// ---------------------------------------------------------------------------
// Empty prompt (shown before any query is entered)
// ---------------------------------------------------------------------------

class _EmptyStateWithRecents extends StatelessWidget {
  const _EmptyStateWithRecents({
    required this.colorScheme,
    required this.textTheme,
    required this.onSearchTap,
  });

  final ColorScheme colorScheme;
  final TextTheme textTheme;
  final void Function(String query) onSearchTap;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Recent searches at the top
          RecentSearches(onSearchTap: onSearchTap),

          // Empty prompt below
          const SizedBox(height: 32),
          Center(
            child: Column(
              children: [
                Icon(
                  Icons.search_rounded,
                  size: 64,
                  color: colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
                ),
                const SizedBox(height: 16),
                Text(
                  'Search for music',
                  style: textTheme.titleMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Find tracks, albums, and artists',
                  style: textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(height: 80), // Bottom padding for mini player
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Error state widget
// ---------------------------------------------------------------------------

class _ErrorState extends ConsumerWidget {
  const _ErrorState({required this.message});

  final String message;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_rounded, size: 48, color: colorScheme.error),
            const SizedBox(height: 16),
            Text(
              message,
              style: textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton.tonal(
              onPressed: () => ref.read(searchStateProvider.notifier).retry(),
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// No-results state widget
// ---------------------------------------------------------------------------

class _NoResults extends StatelessWidget {
  const _NoResults({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.music_off_rounded,
            size: 48,
            color: colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
          ),
          const SizedBox(height: 16),
          Text(
            'No $label found',
            style: textTheme.bodyMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Track result list
// ---------------------------------------------------------------------------

class _TrackResultList extends ConsumerStatefulWidget {
  const _TrackResultList({required this.searchState});

  final SearchState searchState;

  @override
  ConsumerState<_TrackResultList> createState() => _TrackResultListState();
}

class _TrackResultListState extends ConsumerState<_TrackResultList> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    // The provider's state.isLoadingMore guards against duplicate requests.
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent -
            AppDefaults.scrollLoadMoreThreshold) {
      ref.read(searchStateProvider.notifier).loadMore(0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.searchState;

    if (state.error != null && state.tracks.isEmpty) {
      return _ErrorState(message: state.error!);
    }

    if (state.isLoading && state.tracks.isEmpty) {
      return const LoadingShimmer(itemCount: 10, leadingSize: 48);
    }

    if (!state.isLoading && state.tracks.isEmpty) {
      return const _NoResults(label: 'tracks');
    }

    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.only(top: 4, bottom: 80),
      itemCount: state.tracks.length + (state.hasMoreTracks ? 1 : 0),
      itemBuilder: (context, index) {
        if (index >= state.tracks.length) {
          return const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator.adaptive()),
          );
        }

        final track = state.tracks[index];
        return TrackTile(
          track: track,
          onTap: () {
            ref.read(playerStateProvider.notifier).play(track);
          },
          onLongPress: () {
            _showTrackContextMenu(context, ref, track);
          },
        );
      },
    );
  }

  void _showTrackContextMenu(BuildContext context, WidgetRef ref, Track track) {
    final colorScheme = Theme.of(context).colorScheme;

    showModalBottomSheet<void>(
      context: context,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(Icons.playlist_play, color: colorScheme.primary),
              title: const Text('Play next'),
              onTap: () {
                final messenger = ScaffoldMessenger.of(context);
                Navigator.pop(context);
                ref.read(queueProvider.notifier).playNext(track);
                messenger.showSnackBar(
                  SnackBar(
                    content: Text('Playing "${track.title}" next'),
                    behavior: SnackBarBehavior.floating,
                    duration: const Duration(seconds: 2),
                  ),
                );
              },
            ),
            ListTile(
              leading: Icon(Icons.queue_music, color: colorScheme.primary),
              title: const Text('Add to queue'),
              onTap: () {
                final messenger = ScaffoldMessenger.of(context);
                Navigator.pop(context);
                ref.read(queueProvider.notifier).addToQueue(track);
                messenger.showSnackBar(
                  SnackBar(
                    content: Text('Added "${track.title}" to queue'),
                    behavior: SnackBarBehavior.floating,
                    duration: const Duration(seconds: 2),
                  ),
                );
              },
            ),
            ListTile(
              leading: Icon(Icons.playlist_add, color: colorScheme.primary),
              title: const Text('Add to playlist'),
              onTap: () {
                Navigator.pop(context);
                showAddToPlaylistSheet(context, track);
              },
            ),
            ListTile(
              leading: Icon(Icons.download_rounded, color: colorScheme.primary),
              title: const Text('Download'),
              onTap: () {
                final messenger = ScaffoldMessenger.of(context);
                Navigator.pop(context);
                ref.read(downloadsProvider.notifier).download(track);
                messenger.showSnackBar(
                  SnackBar(
                    content: Text('Downloading "${track.title}"'),
                    behavior: SnackBarBehavior.floating,
                    duration: const Duration(seconds: 2),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Album result list
// ---------------------------------------------------------------------------

class _AlbumResultList extends ConsumerStatefulWidget {
  const _AlbumResultList({required this.searchState});

  final SearchState searchState;

  @override
  ConsumerState<_AlbumResultList> createState() => _AlbumResultListState();
}

class _AlbumResultListState extends ConsumerState<_AlbumResultList> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    // The provider's state.isLoadingMore guards against duplicate requests.
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent -
            AppDefaults.scrollLoadMoreThreshold) {
      ref.read(searchStateProvider.notifier).loadMore(1);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.searchState;

    if (state.error != null && state.albums.isEmpty) {
      return _ErrorState(message: state.error!);
    }

    if (state.isLoading && state.albums.isEmpty) {
      return const LoadingShimmer(itemCount: 8, leadingSize: 56);
    }

    if (!state.isLoading && state.albums.isEmpty) {
      return const _NoResults(label: 'albums');
    }

    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.only(top: 4, bottom: 80),
      itemCount: state.albums.length + (state.hasMoreAlbums ? 1 : 0),
      itemBuilder: (context, index) {
        if (index >= state.albums.length) {
          return const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator.adaptive()),
          );
        }

        final album = state.albums[index];
        return AlbumTile(album: album);
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Artist result list
// ---------------------------------------------------------------------------

class _ArtistResultList extends ConsumerStatefulWidget {
  const _ArtistResultList({required this.searchState});

  final SearchState searchState;

  @override
  ConsumerState<_ArtistResultList> createState() => _ArtistResultListState();
}

class _ArtistResultListState extends ConsumerState<_ArtistResultList> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    // The provider's state.isLoadingMore guards against duplicate requests.
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent -
            AppDefaults.scrollLoadMoreThreshold) {
      ref.read(searchStateProvider.notifier).loadMore(2);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.searchState;

    if (state.error != null && state.artists.isEmpty) {
      return _ErrorState(message: state.error!);
    }

    if (state.isLoading && state.artists.isEmpty) {
      return const LoadingShimmer(
        itemCount: 8,
        leadingSize: 48,
        isCircularLeading: true,
      );
    }

    if (!state.isLoading && state.artists.isEmpty) {
      return const _NoResults(label: 'artists');
    }

    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.only(top: 4, bottom: 80),
      itemCount: state.artists.length + (state.hasMoreArtists ? 1 : 0),
      itemBuilder: (context, index) {
        if (index >= state.artists.length) {
          return const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator.adaptive()),
          );
        }

        final artist = state.artists[index];
        return ArtistTile(
          artist: artist,
          onTap: () {
            context.push('/artist/${artist.id}');
          },
        );
      },
    );
  }
}
