import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:bitperfect/core/network/failover_client.dart';
import 'package:bitperfect/features/search/data/search_datasource.dart';
import 'package:bitperfect/features/search/data/search_repository_impl.dart';
import 'package:bitperfect/features/search/domain/album.dart';
import 'package:bitperfect/features/search/domain/artist.dart';
import 'package:bitperfect/features/search/domain/search_repository.dart';
import 'package:bitperfect/features/search/domain/track.dart';

// ---------------------------------------------------------------------------
// Infrastructure providers
// ---------------------------------------------------------------------------

/// Singleton [FailoverClient] shared across the app.
final failoverClientProvider = Provider<FailoverClient>(
  (ref) => FailoverClient(),
);

/// Remote data source backed by the failover HTTP client.
final searchDatasourceProvider = Provider<SearchRemoteDatasource>(
  (ref) => SearchRemoteDatasource(client: ref.watch(failoverClientProvider)),
);

/// Search repository that parses raw JSON into domain models.
final searchRepositoryProvider = Provider<SearchRepository>(
  (ref) =>
      SearchRepositoryImpl(datasource: ref.watch(searchDatasourceProvider)),
);

// ---------------------------------------------------------------------------
// UI state providers
// ---------------------------------------------------------------------------

/// The current search query entered by the user.
final searchQueryProvider = StateProvider<String>((ref) => '');

/// Index of the active tab: 0 = Tracks, 1 = Albums, 2 = Artists.
final searchTabProvider = StateProvider<int>((ref) => 0);

// ---------------------------------------------------------------------------
// Search state model
// ---------------------------------------------------------------------------

/// Immutable snapshot of the current search state.
class SearchState {
  const SearchState({
    this.tracks = const [],
    this.albums = const [],
    this.artists = const [],
    this.isLoading = false,
    this.isLoadingMore = false,
    this.error,
    this.hasMoreTracks = true,
    this.hasMoreAlbums = true,
    this.hasMoreArtists = true,
    this.trackOffset = 0,
    this.albumOffset = 0,
    this.artistOffset = 0,
  });

  /// Current list of track results (accumulated across pages).
  final List<Track> tracks;

  /// Current list of album results (accumulated across pages).
  final List<Album> albums;

  /// Current list of artist results (accumulated across pages).
  final List<Artist> artists;

  /// Whether an initial search request is currently in flight.
  final bool isLoading;

  /// Whether a "load more" (pagination) request is currently in flight.
  final bool isLoadingMore;

  /// Human-readable error message, or `null` if no error.
  final String? error;

  /// Whether more track pages are available from the server.
  final bool hasMoreTracks;

  /// Whether more album pages are available from the server.
  final bool hasMoreAlbums;

  /// Whether more artist pages are available from the server.
  final bool hasMoreArtists;

  /// Pagination offset for the next track page.
  final int trackOffset;

  /// Pagination offset for the next album page.
  final int albumOffset;

  /// Pagination offset for the next artist page.
  final int artistOffset;

  /// Returns a copy with the given fields replaced.
  SearchState copyWith({
    List<Track>? tracks,
    List<Album>? albums,
    List<Artist>? artists,
    bool? isLoading,
    bool? isLoadingMore,
    String? error,
    bool clearError = false,
    bool? hasMoreTracks,
    bool? hasMoreAlbums,
    bool? hasMoreArtists,
    int? trackOffset,
    int? albumOffset,
    int? artistOffset,
  }) {
    return SearchState(
      tracks: tracks ?? this.tracks,
      albums: albums ?? this.albums,
      artists: artists ?? this.artists,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      error: clearError ? null : (error ?? this.error),
      hasMoreTracks: hasMoreTracks ?? this.hasMoreTracks,
      hasMoreAlbums: hasMoreAlbums ?? this.hasMoreAlbums,
      hasMoreArtists: hasMoreArtists ?? this.hasMoreArtists,
      trackOffset: trackOffset ?? this.trackOffset,
      albumOffset: albumOffset ?? this.albumOffset,
      artistOffset: artistOffset ?? this.artistOffset,
    );
  }

  /// Whether there are no results at all across all categories.
  bool get isEmpty => tracks.isEmpty && albums.isEmpty && artists.isEmpty;
}

// ---------------------------------------------------------------------------
// Search state notifier
// ---------------------------------------------------------------------------

/// Number of items fetched per page.
const int _kPageSize = 25;

/// Manages search state with explicit submit and infinite-scroll pagination
/// for tracks, albums, and artists.
class SearchNotifier extends StateNotifier<SearchState> {
  SearchNotifier(this._repository) : super(const SearchState());

  final SearchRepository _repository;

  String _lastQuery = '';

  /// Cancel token for the current in-flight search request.
  /// When a new search is initiated, any previous request is cancelled.
  CancelToken? _searchCancelToken;

  // -------------------------------------------------------------------------
  // Public API
  // -------------------------------------------------------------------------

  /// Triggers a search. Only called on explicit user action (tap search
  /// button or press keyboard search key) to conserve API calls.
  void search(String query) {
    final trimmed = query.trim();

    if (trimmed.isEmpty) {
      _lastQuery = '';
      state = const SearchState();
      return;
    }

    // Don't re-fetch if the query hasn't changed and we already have results.
    if (trimmed == _lastQuery && !state.isEmpty) return;

    _search(trimmed);
  }

  /// Clears results and resets state.
  void clear() {
    _searchCancelToken?.cancel('Search cleared');
    _searchCancelToken = null;
    _lastQuery = '';
    state = const SearchState();
  }

  /// Loads the next page of results for the given [tabIndex]:
  /// 0 = tracks, 1 = albums, 2 = artists.
  Future<void> loadMore(int tabIndex) async {
    // Prevent duplicate requests while loading initial results or more pages.
    if (state.isLoading || state.isLoadingMore) return;
    if (_lastQuery.isEmpty) return;

    switch (tabIndex) {
      case 0:
        if (!state.hasMoreTracks) return;
        await _loadMoreTracks();
        break;
      case 1:
        if (!state.hasMoreAlbums) return;
        await _loadMoreAlbums();
        break;
      case 2:
        if (!state.hasMoreArtists) return;
        await _loadMoreArtists();
        break;
    }
  }

  /// Retries the last search after an error.
  void retry() {
    if (_lastQuery.isNotEmpty) {
      _search(_lastQuery);
    }
  }

  // -------------------------------------------------------------------------
  // Private helpers
  // -------------------------------------------------------------------------

  Future<void> _search(String query) async {
    // Cancel any in-flight search request to prevent race conditions.
    _searchCancelToken?.cancel('New search started');
    _searchCancelToken = CancelToken();
    final cancelToken = _searchCancelToken;

    _lastQuery = query;
    state = const SearchState().copyWith(isLoading: true);

    try {
      final results = await Future.wait([
        _repository.searchTracks(
          query,
          limit: _kPageSize,
          cancelToken: cancelToken,
        ),
        _repository.searchAlbums(
          query,
          limit: _kPageSize,
          cancelToken: cancelToken,
        ),
        _repository.searchArtists(
          query,
          limit: _kPageSize,
          cancelToken: cancelToken,
        ),
      ]);

      // If the token was cancelled while we were waiting, don't update state.
      if (cancelToken?.isCancelled ?? false) return;

      final trackResult = results[0];
      final albumResult = results[1];
      final artistResult = results[2];

      state = SearchState(
        tracks: trackResult.tracks,
        albums: albumResult.albums,
        artists: artistResult.artists,
        hasMoreTracks: trackResult.tracks.length >= _kPageSize,
        hasMoreAlbums: albumResult.albums.length >= _kPageSize,
        hasMoreArtists: artistResult.artists.length >= _kPageSize,
        trackOffset: trackResult.tracks.length,
        albumOffset: albumResult.albums.length,
        artistOffset: artistResult.artists.length,
      );
    } on DioException catch (e) {
      // Ignore cancellation errors - they're expected when user types quickly.
      if (e.type == DioExceptionType.cancel) return;
      state = state.copyWith(isLoading: false, error: _friendlyError(e));
    } catch (e) {
      state = state.copyWith(isLoading: false, error: _friendlyError(e));
    }
  }

  Future<void> _loadMoreTracks() async {
    state = state.copyWith(isLoadingMore: true, clearError: true);
    try {
      final result = await _repository.searchTracks(
        _lastQuery,
        offset: state.trackOffset,
        limit: _kPageSize,
      );
      final newTracks = result.tracks;
      state = state.copyWith(
        isLoadingMore: false,
        tracks: [...state.tracks, ...newTracks],
        trackOffset: state.trackOffset + newTracks.length,
        hasMoreTracks: newTracks.length >= _kPageSize,
      );
    } catch (e) {
      state = state.copyWith(isLoadingMore: false, error: _friendlyError(e));
    }
  }

  Future<void> _loadMoreAlbums() async {
    state = state.copyWith(isLoadingMore: true, clearError: true);
    try {
      final result = await _repository.searchAlbums(
        _lastQuery,
        offset: state.albumOffset,
        limit: _kPageSize,
      );
      final newAlbums = result.albums;
      state = state.copyWith(
        isLoadingMore: false,
        albums: [...state.albums, ...newAlbums],
        albumOffset: state.albumOffset + newAlbums.length,
        hasMoreAlbums: newAlbums.length >= _kPageSize,
      );
    } catch (e) {
      state = state.copyWith(isLoadingMore: false, error: _friendlyError(e));
    }
  }

  Future<void> _loadMoreArtists() async {
    state = state.copyWith(isLoadingMore: true, clearError: true);
    try {
      final result = await _repository.searchArtists(
        _lastQuery,
        offset: state.artistOffset,
        limit: _kPageSize,
      );
      final newArtists = result.artists;
      state = state.copyWith(
        isLoadingMore: false,
        artists: [...state.artists, ...newArtists],
        artistOffset: state.artistOffset + newArtists.length,
        hasMoreArtists: newArtists.length >= _kPageSize,
      );
    } catch (e) {
      state = state.copyWith(isLoadingMore: false, error: _friendlyError(e));
    }
  }

  String _friendlyError(Object error) {
    final msg = error.toString();
    if (msg.contains('AllServersDownException')) {
      return 'Unable to reach the server. Please check your connection.';
    }
    if (msg.contains('SocketException') || msg.contains('NetworkException')) {
      return 'Network error. Please check your internet connection.';
    }
    return 'Something went wrong. Please try again.';
  }
}

// ---------------------------------------------------------------------------
// Search notifier provider
// ---------------------------------------------------------------------------

/// The main search state provider. Widgets watch this to render results.
final searchStateProvider = StateNotifierProvider<SearchNotifier, SearchState>((
  ref,
) {
  final repository = ref.watch(searchRepositoryProvider);
  return SearchNotifier(repository);
});
