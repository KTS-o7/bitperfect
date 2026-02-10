import '../constants/api_constants.dart';

/// Available cover art sizes (in pixels).
///
/// These correspond to the image resolutions hosted on the Tidal CDN.
abstract class CoverArtSize {
  CoverArtSize._();

  static const int tiny = 80;
  static const int small = 160;
  static const int medium = 320;
  static const int large = 640;
  static const int extraLarge = 750;
  static const int max = 1280;

  /// All available sizes, smallest to largest.
  static const List<int> all = [tiny, small, medium, large, extraLarge, max];
}

/// Builds a Tidal CDN cover art URL from a [coverId].
///
/// The cover ID (as returned by the API) uses dashes as path separators, e.g.
/// `"a1b2c3d4-e5f6-7890-abcd-ef1234567890"`. The CDN expects slashes instead,
/// so dashes are replaced before constructing the URL.
///
/// Returns `null` when [coverId] is `null` or empty.
///
/// Example:
/// ```dart
/// final url = buildCoverArtUrl('a1b2-c3d4', size: 640);
/// // => https://resources.tidal.com/images/a1b2/c3d4/640x640.jpg
/// ```
String? buildCoverArtUrl(String? coverId, {int size = 320}) {
  if (coverId == null || coverId.isEmpty) {
    return null;
  }

  // Validate the requested size; fall back to default if invalid.
  final resolvedSize =
      ApiConstants.availableImageSizes.contains(size)
          ? size
          : ApiConstants.defaultImageSize;

  // Replace dashes with slashes to form the CDN path.
  final processedId = coverId.replaceAll('-', '/');

  return '${ApiConstants.imageBaseUrl}/$processedId/${resolvedSize}x$resolvedSize.jpg';
}

/// Returns the nearest available size that is >= [desiredSize].
///
/// If [desiredSize] is larger than the biggest available size, the biggest
/// size is returned.
int nearestCoverArtSize(int desiredSize) {
  for (final available in CoverArtSize.all) {
    if (available >= desiredSize) return available;
  }
  return CoverArtSize.max;
}
