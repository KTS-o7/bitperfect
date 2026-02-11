import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:bitperfect/features/home/presentation/home_page.dart';
import 'package:bitperfect/features/search/presentation/search_page.dart';
import 'package:bitperfect/features/album/presentation/album_detail_page.dart';
import 'package:bitperfect/features/player/presentation/now_playing_page.dart';
import 'package:bitperfect/features/player/presentation/queue_page.dart';
import 'package:bitperfect/features/lyrics/presentation/lyrics_page.dart';
import 'package:bitperfect/features/stats/presentation/stats_page.dart';
import 'package:bitperfect/features/settings/presentation/settings_page.dart';
import 'package:bitperfect/features/library/presentation/favorites_page.dart';
import 'package:bitperfect/features/library/presentation/history_page.dart';
import 'package:bitperfect/features/artist/presentation/artist_detail_page.dart';
import 'package:bitperfect/features/playlists/presentation/playlists_page.dart';
import 'package:bitperfect/features/playlists/presentation/playlist_detail_page.dart';
import 'package:bitperfect/features/player/presentation/mini_player.dart';
import 'package:bitperfect/features/player/presentation/resume_playback_prompt.dart';
import 'package:bitperfect/shared/widgets/offline_banner.dart';

/// Global navigator key used by GoRouter and available to the rest of the app
/// for imperative navigation when needed (e.g. deep links, notifications).
final GlobalKey<NavigatorState> _rootNavigatorKey = GlobalKey<NavigatorState>(
  debugLabel: 'root',
);

final GlobalKey<NavigatorState> _shellNavigatorKey = GlobalKey<NavigatorState>(
  debugLabel: 'shell',
);

/// Riverpod provider that exposes the application [GoRouter].
final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    debugLogDiagnostics: true,
    initialLocation: '/',
    routes: [
      // --------------------------------------------------------------------
      // ShellRoute: wraps child pages with a persistent MiniPlayer at the
      // bottom and a BottomNavigationBar for main sections.
      // --------------------------------------------------------------------
      ShellRoute(
        navigatorKey: _shellNavigatorKey,
        builder: (BuildContext context, GoRouterState state, Widget child) {
          return _MiniPlayerShell(routerState: state, child: child);
        },
        routes: [
          // -- Home ---------------------------------------------------------
          GoRoute(
            path: '/',
            name: 'home',
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: HomePage()),
          ),

          // -- Search -------------------------------------------------------
          GoRoute(
            path: '/search',
            name: 'search',
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: SearchPage()),
          ),

          // -- Playlists ----------------------------------------------------
          GoRoute(
            path: '/playlists',
            name: 'playlists',
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: PlaylistsPage()),
          ),

          // -- Playlist detail ----------------------------------------------
          GoRoute(
            path: '/playlist/:id',
            name: 'playlistDetail',
            builder: (context, state) {
              final playlistId = state.pathParameters['id'];
              if (playlistId == null || playlistId.isEmpty) {
                // Fallback for malformed deep links
                return const HomePage();
              }
              return PlaylistDetailPage(playlistId: playlistId);
            },
          ),

          // -- Favorites ----------------------------------------------------
          GoRoute(
            path: '/favorites',
            name: 'favorites',
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: FavoritesPage()),
          ),

          // -- History (accessible via deep link or settings) ---------------
          GoRoute(
            path: '/history',
            name: 'history',
            builder: (context, state) => const HistoryPage(),
          ),

          // -- Settings -----------------------------------------------------
          GoRoute(
            path: '/settings',
            name: 'settings',
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: SettingsPage()),
          ),

          // -- Album detail -------------------------------------------------
          GoRoute(
            path: '/album/:id',
            name: 'albumDetail',
            builder: (context, state) {
              final albumId = state.pathParameters['id'];
              if (albumId == null || albumId.isEmpty) {
                // Fallback for malformed deep links
                return const HomePage();
              }
              return AlbumDetailPage(albumId: albumId);
            },
          ),

          // -- Stats --------------------------------------------------------
          GoRoute(
            path: '/stats',
            name: 'stats',
            builder: (context, state) => const StatsPage(),
          ),

          // -- Artist detail --------------------------------------------------
          GoRoute(
            path: '/artist/:id',
            name: 'artistDetail',
            builder: (context, state) {
              final idParam = state.pathParameters['id'];
              if (idParam == null || idParam.isEmpty) {
                // Fallback for malformed deep links
                return const HomePage();
              }
              final artistId = int.tryParse(idParam);
              if (artistId == null) {
                // Invalid ID format
                return const HomePage();
              }
              return ArtistDetailPage(artistId: artistId);
            },
          ),
        ],
      ),

      // --------------------------------------------------------------------
      // Full-screen routes (no MiniPlayer shell) -- these overlay the
      // entire screen and are pushed on the root navigator.
      // --------------------------------------------------------------------

      // -- Now Playing (full screen) ----------------------------------------
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/now-playing',
        name: 'nowPlaying',
        pageBuilder: (context, state) => CustomTransitionPage(
          key: state.pageKey,
          child: const NowPlayingPage(),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            return SlideTransition(
              position:
                  Tween<Offset>(
                    begin: const Offset(0, 1),
                    end: Offset.zero,
                  ).animate(
                    CurvedAnimation(
                      parent: animation,
                      curve: Curves.easeOutCubic,
                    ),
                  ),
              child: child,
            );
          },
        ),
      ),

      // -- Queue ------------------------------------------------------------
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/queue',
        name: 'queue',
        pageBuilder: (context, state) => CustomTransitionPage(
          key: state.pageKey,
          child: const QueuePage(),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            return SlideTransition(
              position:
                  Tween<Offset>(
                    begin: const Offset(1, 0),
                    end: Offset.zero,
                  ).animate(
                    CurvedAnimation(
                      parent: animation,
                      curve: Curves.easeOutCubic,
                    ),
                  ),
              child: child,
            );
          },
        ),
      ),

      // -- Lyrics -----------------------------------------------------------
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/lyrics',
        name: 'lyrics',
        pageBuilder: (context, state) => CustomTransitionPage(
          key: state.pageKey,
          child: const LyricsPage(),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            return SlideTransition(
              position:
                  Tween<Offset>(
                    begin: const Offset(0, 1),
                    end: Offset.zero,
                  ).animate(
                    CurvedAnimation(
                      parent: animation,
                      curve: Curves.easeOutCubic,
                    ),
                  ),
              child: child,
            );
          },
        ),
      ),
    ],
  );
});

/// The five main bottom nav destinations and their paths.
const _navItems = [
  _NavItem(path: '/', icon: Icons.home_rounded, label: 'Home'),
  _NavItem(path: '/search', icon: Icons.search_rounded, label: 'Search'),
  _NavItem(
    path: '/playlists',
    icon: Icons.queue_music_rounded,
    label: 'Playlists',
  ),
  _NavItem(
    path: '/favorites',
    icon: Icons.favorite_rounded,
    label: 'Favorites',
  ),
  _NavItem(path: '/settings', icon: Icons.settings_rounded, label: 'Settings'),
];

class _NavItem {
  const _NavItem({required this.path, required this.icon, required this.label});
  final String path;
  final IconData icon;
  final String label;
}

/// A scaffold that places the [MiniPlayer] widget at the bottom of the screen,
/// a [BottomNavigationBar] below it, and renders the current routed [child].
class _MiniPlayerShell extends StatelessWidget {
  const _MiniPlayerShell({required this.routerState, required this.child});

  final GoRouterState routerState;
  final Widget child;

  int _currentIndex() {
    final path = routerState.uri.toString();

    // Check for exact match first
    for (int i = 0; i < _navItems.length; i++) {
      if (_navItems[i].path == path) return i;
    }

    // Handle sub-routes - map detail pages to their parent nav item
    // /album/:id, /artist/:id -> Search (index 1)
    // /playlist/:id -> Playlists (index 2)
    // /history -> Settings (index 4) - accessed from settings
    // /stats -> Settings (index 4) - accessed from settings
    if (path.startsWith('/album/') || path.startsWith('/artist/')) {
      return 1; // Search
    }
    if (path.startsWith('/playlist/')) {
      return 2; // Playlists
    }
    if (path == '/history' || path == '/stats') {
      return 4; // Settings
    }

    return 0; // Default to Home
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final currentIndex = _currentIndex();

    return Scaffold(
      body: Column(
        children: [
          // Offline banner at the very top
          const OfflineBanner(),
          // Main content area
          Expanded(
            child: Stack(
              children: [
                // The routed page fills the entire area
                Positioned.fill(child: child),
                // MiniPlayer pinned above the bottom nav bar
                const Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: MiniPlayer(),
                ),
                // Resume playback prompt at the top
                const Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  child: ResumePlaybackPrompt(),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: currentIndex,
        onDestinationSelected: (index) {
          context.go(_navItems[index].path);
        },
        backgroundColor: colorScheme.surface,
        indicatorColor: colorScheme.primaryContainer,
        destinations: _navItems
            .map(
              (item) => NavigationDestination(
                icon: Icon(item.icon),
                label: item.label,
              ),
            )
            .toList(),
      ),
    );
  }
}
