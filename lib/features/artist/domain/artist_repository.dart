import 'package:bitperfect/features/artist/domain/artist_detail.dart';
import 'package:bitperfect/features/search/domain/track.dart';

/// Abstract interface for fetching artist details and mixes.
abstract class ArtistRepository {
  Future<ArtistDetail> getArtist(int artistId);
  Future<List<Track>> getArtistMix(String mixId);
}
