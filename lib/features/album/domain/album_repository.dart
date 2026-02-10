import 'album_detail.dart';

/// Contract for fetching album detail (metadata + tracklist).
///
/// Implementations may fetch from the network, return cached data, or combine
/// both strategies.
abstract class AlbumRepository {
  /// Retrieves the full detail of an album by its [albumId].
  ///
  /// Returns an [AlbumDetail] containing the album metadata and its complete
  /// track list.
  Future<AlbumDetail> getAlbumDetail(int albumId);
}
