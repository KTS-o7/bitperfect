import 'album.dart';
import 'artist.dart';
import 'track.dart';

/// Aggregated search results returned by the search repository.
///
/// Depending on which search method was called, only the relevant list will be
/// populated. For example, [searchTracks] returns a [SearchResult] with
/// [tracks] filled in and [albums] / [artists] left empty.
class SearchResult {
  const SearchResult({
    this.tracks = const [],
    this.albums = const [],
    this.artists = const [],
    this.totalTracks = 0,
    this.totalAlbums = 0,
    this.totalArtists = 0,
    this.offset = 0,
    this.limit = 20,
  });

  /// Tracks returned by the current page of results.
  final List<Track> tracks;

  /// Albums returned by the current page of results.
  final List<Album> albums;

  /// Artists returned by the current page of results.
  final List<Artist> artists;

  /// Total number of matching tracks on the server (for pagination).
  final int totalTracks;

  /// Total number of matching albums on the server (for pagination).
  final int totalAlbums;

  /// Total number of matching artists on the server (for pagination).
  final int totalArtists;

  /// The offset of the current page.
  final int offset;

  /// The page size / limit used for the request.
  final int limit;

  /// Whether there are more track results available beyond this page.
  bool get hasMoreTracks => offset + tracks.length < totalTracks;

  /// Whether there are more album results available beyond this page.
  bool get hasMoreAlbums => offset + albums.length < totalAlbums;

  /// Whether there are more artist results available beyond this page.
  bool get hasMoreArtists => offset + artists.length < totalArtists;

  /// An empty result set.
  static const SearchResult empty = SearchResult();

  @override
  String toString() =>
      'SearchResult(tracks: ${tracks.length}/$totalTracks, '
      'albums: ${albums.length}/$totalAlbums, '
      'artists: ${artists.length}/$totalArtists, '
      'offset: $offset, limit: $limit)';
}
