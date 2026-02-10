import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:bitperfect/features/lyrics/data/lyrics_datasource.dart';
import 'package:bitperfect/features/lyrics/data/lyrics_repository_impl.dart';
import 'package:bitperfect/features/lyrics/domain/lyrics_repository.dart';
import 'package:bitperfect/features/lyrics/domain/synced_lyrics.dart';
import 'package:bitperfect/features/player/presentation/audio_player_provider.dart';

// ---------------------------------------------------------------------------
// Infrastructure providers
// ---------------------------------------------------------------------------

/// Singleton [LyricsRemoteDatasource] for fetching lyrics from the API.
final lyricsDatasourceProvider = Provider<LyricsRemoteDatasource>(
  (ref) {
    final datasource = LyricsRemoteDatasource();
    ref.onDispose(datasource.dispose);
    return datasource;
  },
);

/// Lyrics repository with in-memory caching.
final lyricsRepositoryProvider = Provider<LyricsRepository>(
  (ref) => LyricsRepositoryImpl(
    datasource: ref.watch(lyricsDatasourceProvider),
  ),
);

// ---------------------------------------------------------------------------
// UI state provider
// ---------------------------------------------------------------------------

/// Provides lyrics for the currently playing track.
///
/// Automatically re-fetches whenever the current track changes by watching
/// [playerStateProvider] and comparing the track ID. Returns `null` when no
/// track is loaded.
final currentLyricsProvider = FutureProvider.autoDispose<SyncedLyrics?>(
  (ref) async {
    final playerState = ref.watch(playerStateProvider);
    final track = playerState.currentTrack;

    if (track == null) return null;

    final repository = ref.read(lyricsRepositoryProvider);
    return repository.getLyrics(
      track.id,
      track.title,
      track.primaryArtist,
    );
  },
);
