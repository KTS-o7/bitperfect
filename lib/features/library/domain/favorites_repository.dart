import 'package:bitperfect/features/search/domain/track.dart';

/// Abstract interface for favorites persistence.
abstract class FavoritesRepository {
  Future<void> init();
  Future<List<Track>> getAll();
  Future<void> add(Track track);
  Future<void> remove(int trackId);
  Future<bool> isFavorite(int trackId);
}
