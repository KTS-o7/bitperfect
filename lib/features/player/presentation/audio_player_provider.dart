import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:audio_service/audio_service.dart' hide PlaybackState;
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart' hide PlayerState;

import 'package:bitperfect/core/constants/api_constants.dart';
import 'package:bitperfect/core/constants/quality_tiers.dart';
import 'package:bitperfect/features/player/data/stream_datasource.dart';
import 'package:bitperfect/features/player/data/stream_repository_impl.dart';
import 'package:bitperfect/features/player/domain/playback_state.dart';
import 'package:bitperfect/features/player/domain/queue_item.dart';
import 'package:bitperfect/features/player/domain/stream_manifest.dart';
import 'package:audio_session/audio_session.dart';
import 'package:bitperfect/core/audio/audio_session_manager.dart';
import 'package:bitperfect/features/player/presentation/audio_handler.dart';
import 'package:bitperfect/features/search/domain/track.dart';
import 'package:bitperfect/features/library/presentation/history_providers.dart';
import 'package:bitperfect/features/player/data/recommendations_datasource.dart';
import 'package:bitperfect/features/player/presentation/sleep_timer_provider.dart';
import 'package:bitperfect/features/search/presentation/search_providers.dart';
import 'package:bitperfect/features/stats/data/listening_record.dart';
import 'package:bitperfect/features/stats/data/listening_stats_repository.dart';
import 'package:bitperfect/features/downloads/presentation/downloads_providers.dart';
import 'package:bitperfect/main.dart';

// ---------------------------------------------------------------------------
// Infrastructure providers
// ---------------------------------------------------------------------------

/// Singleton [AudioPlayer] instance from just_audio.
///
/// IMPORTANT: This provider must be overridden in main.dart with the
/// AudioPlayer instance that was initialized with AudioService.
/// Buffer configuration is set during AudioService.init().
final audioPlayerProvider = Provider<AudioPlayer>((ref) {
  // This will be overridden in main.dart
  throw UnimplementedError(
    'audioPlayerProvider must be overridden with the AudioService-initialized player',
  );
});

/// The audio handler that bridges just_audio with audio_service for
/// media notifications and OS-level transport controls.
///
/// IMPORTANT: This provider must be overridden in main.dart with the
/// handler returned by AudioService.init().
final audioHandlerProvider = Provider<BitPerfectAudioHandler>((ref) {
  // This will be overridden in main.dart
  throw UnimplementedError(
    'audioHandlerProvider must be overridden with the AudioService-initialized handler',
  );
});

/// Audio session manager for handling interruptions and headphone disconnects.
/// IMPORTANT: This provider must be overridden in main.dart with the
/// configured AudioSessionManager instance.
final audioSessionManagerProvider = Provider<AudioSessionManager>((ref) {
  throw UnimplementedError(
    'audioSessionManagerProvider must be overridden with configured manager',
  );
});

/// Remote data source for resolving stream URLs.
final streamDatasourceProvider = Provider<StreamRemoteDatasource>((ref) {
  return StreamRemoteDatasource(ref.watch(failoverClientProvider));
});

/// Repository with caching layer on top of the stream data source.
final streamRepositoryProvider = Provider<StreamRepositoryImpl>((ref) {
  return StreamRepositoryImpl(ref.watch(streamDatasourceProvider));
});

/// User's preferred audio quality tier.
final qualityPreferenceProvider = StateProvider<QualityTier>(
  (ref) => QualityTier.high,
);

// ---------------------------------------------------------------------------
// Shuffle & repeat state
// ---------------------------------------------------------------------------

/// Whether shuffle mode is enabled.
final shuffleEnabledProvider = StateProvider<bool>((ref) => false);

/// Repeat mode: off, all (loop queue), or one (loop current track).
enum RepeatMode { off, all, one }

/// Current repeat mode.
final repeatModeProvider = StateProvider<RepeatMode>((ref) => RepeatMode.off);

/// Whether auto-play recommendations is enabled.
final autoplayEnabledProvider = StateProvider<bool>((ref) => true);

/// Whether to force the selected quality (no automatic fallback).
final forceQualityProvider = StateProvider<bool>((ref) => false);

/// Whether to only stream lossless on WiFi (falls back to High on mobile data).
final wifiOnlyLosslessProvider = StateProvider<bool>((ref) => false);

/// Buffer duration in seconds before playback starts.
/// Higher values = more buffering before play, smoother playback on poor connections.
/// Lower values = faster start, but may rebuffer more often.
final bufferDurationProvider = StateProvider<int>((ref) => 30);

/// Connectivity instance for checking network type.
final connectivityProvider = Provider<Connectivity>((ref) => Connectivity());

/// Stream of playback error messages for UI notifications.
///
/// Widgets can listen to this to show SnackBars when playback fails.
final playbackErrorStreamProvider = StreamProvider<String>((ref) {
  final notifier = ref.watch(playerStateProvider.notifier);
  return notifier.errorStream;
});

/// Recommendations data source for auto-play.
final recommendationsDatasourceProvider = Provider<RecommendationsDatasource>((
  ref,
) {
  return RecommendationsDatasource(ref.watch(failoverClientProvider));
});

/// Repository for listening stats storage.
final listeningStatsRepositoryProvider = Provider<ListeningStatsRepository>((
  ref,
) {
  return ListeningStatsRepository();
});

// ---------------------------------------------------------------------------
// Player state provider
// ---------------------------------------------------------------------------

/// The main player state provider. Widgets watch this to render playback UI.
final playerStateProvider = StateNotifierProvider<PlayerNotifier, PlayerState>((
  ref,
) {
  AudioSessionManager? audioSessionManager;
  try {
    audioSessionManager = ref.watch(audioSessionManagerProvider);
  } catch (_) {
    // Provider not overridden yet, will be null
  }
  return PlayerNotifier(
    player: ref.watch(audioPlayerProvider),
    repository: ref.watch(streamRepositoryProvider),
    qualityRef: ref,
    audioHandler: ref.watch(audioHandlerProvider),
    queueNotifier: ref.watch(queueProvider.notifier),
    audioSessionManager: audioSessionManager,
  );
});

/// Exposes the rebuffer count for the current track (for Stats for Nerds).
final rebufferCountProvider = Provider<int>((ref) {
  // This triggers a read whenever player state changes
  ref.watch(playerStateProvider);
  return ref.read(playerStateProvider.notifier).rebufferCount;
});

/// The playback queue provider. Widgets watch this for the upcoming track list.
final queueProvider = StateNotifierProvider<QueueNotifier, List<QueueItem>>((
  ref,
) {
  return QueueNotifier(
    repository: ref.watch(streamRepositoryProvider),
    qualityRef: ref,
  );
});

// ---------------------------------------------------------------------------
// PlayerNotifier
// ---------------------------------------------------------------------------

/// Manages the audio player state, orchestrating stream resolution, audio
/// playback, and integration with the audio handler for media notifications.
///
/// Listens to the [AudioPlayer] event streams (position, duration, buffered
/// position, player state) and maps them into our immutable [PlayerState].
class PlayerNotifier extends StateNotifier<PlayerState> {
  PlayerNotifier({
    required AudioPlayer player,
    required StreamRepositoryImpl repository,
    required Ref qualityRef,
    required BitPerfectAudioHandler audioHandler,
    required QueueNotifier queueNotifier,
    AudioSessionManager? audioSessionManager,
  }) : _player = player,
       _repository = repository,
       _qualityRef = qualityRef,
       _audioHandler = audioHandler,
       _queueNotifier = queueNotifier,
       _audioSessionManager = audioSessionManager,
       super(PlayerState.initial) {
    _init();
  }

  final AudioPlayer _player;
  final StreamRepositoryImpl _repository;
  final Ref _qualityRef;
  final BitPerfectAudioHandler _audioHandler;
  final QueueNotifier _queueNotifier;
  final AudioSessionManager? _audioSessionManager;

  final List<StreamSubscription<dynamic>> _subscriptions = [];

  /// Stream controller for emitting error messages to the UI.
  final _errorStreamController = StreamController<String>.broadcast();

  /// Stream of error messages that widgets can listen to for SnackBar notifications.
  Stream<String> get errorStream => _errorStreamController.stream;

  /// Sets error state and emits to error stream for UI notification.
  void _setError(dynamic error) {
    final message = error is String ? error : _friendlyError(error);
    state = state.copyWith(status: PlaybackState.error, errorMessage: message);
    _errorStreamController.add(message);
  }

  /// Maximum 403-recovery retries allowed per track play attempt.
  static const int _maxRetries = 2;

  /// Current retry count for the actively playing track.
  int _retryCount = 0;

  /// Throttle for position updates to reduce state changes and battery drain.
  DateTime? _lastPositionUpdate;
  static const _positionUpdateInterval = Duration(milliseconds: 500);

  /// Throttle for buffered position updates.
  DateTime? _lastBufferedUpdate;
  static const _bufferedUpdateInterval = Duration(milliseconds: 1000);

  /// Debounce timer for saving playback state.
  Timer? _saveStateDebounceTimer;

  /// Tracking for listening stats: the track that started playing.
  Track? _trackBeingListened;

  /// Tracking for listening stats: when the current track started playing.
  DateTime? _trackStartTime;

  /// Tracking for listening stats: accumulated listened seconds for current track.
  int _accumulatedListenedSeconds = 0;

  /// Whether the player was playing (for tracking pause/resume).
  bool _wasPlaying = false;

  /// Count of rebuffer events (when playback stalls due to empty buffer).
  int _rebufferCount = 0;

  /// Whether we were playing before a buffering event (to detect rebuffers).
  bool _wasPlayingBeforeBuffer = false;

  /// Last known position for stall detection.
  Duration _lastKnownPosition = Duration.zero;

  /// Timer for detecting playback stalls.
  Timer? _stallDetectionTimer;

  /// Number of consecutive stall checks with no progress.
  int _stallCheckCount = 0;

  /// Number of stall recovery attempts for the current track.
  int _stallRecoveryAttempts = 0;

  /// Maximum stall recovery attempts before giving up.
  static const int _maxStallRecoveryAttempts = 3;

  /// Whether playback was active before an interruption (for resume logic).
  bool _wasPlayingBeforeInterruption = false;

  /// Subscriptions to audio session events.
  StreamSubscription<AudioInterruptionEvent>? _interruptionSubscription;
  StreamSubscription<void>? _becomingNoisySubscription;

  // -------------------------------------------------------------------------
  // Initialisation
  // -------------------------------------------------------------------------

  void _init() {
    // Wire up the audio handler callbacks for OS media control events.
    _audioHandler.onPlaybackCompleted = _onPlaybackCompleted;
    _audioHandler.onSkipToNext = skipToNext;
    _audioHandler.onSkipToPrevious = skipToPrevious;

    // Wire OS shuffle/repeat controls to our providers.
    _audioHandler.onShuffleModeChanged = (enabled) {
      _qualityRef.read(shuffleEnabledProvider.notifier).state = enabled;
      // Persist shuffle state
      _qualityRef.read(preferencesServiceProvider).setShuffleEnabled(enabled);
      if (enabled) {
        _queueNotifier.enableShuffle();
      } else {
        _queueNotifier.disableShuffle();
      }
    };
    _audioHandler.onRepeatModeChanged = (mode) {
      RepeatMode repeatMode;
      switch (mode) {
        case AudioServiceRepeatMode.none:
          repeatMode = RepeatMode.off;
          break;
        case AudioServiceRepeatMode.one:
          repeatMode = RepeatMode.one;
          break;
        case AudioServiceRepeatMode.all:
        case AudioServiceRepeatMode.group:
          repeatMode = RepeatMode.all;
          break;
      }
      _qualityRef.read(repeatModeProvider.notifier).state = repeatMode;
      // Persist repeat mode
      _qualityRef
          .read(preferencesServiceProvider)
          .setRepeatMode(
            repeatMode == RepeatMode.off
                ? 'off'
                : repeatMode == RepeatMode.one
                ? 'one'
                : 'all',
          );
    };

    // Wire the sleep timer to pause playback when it fires.
    _qualityRef.read(sleepTimerProvider.notifier).onTimerFired = () {
      pause();
    };

    // Listen to just_audio position updates (throttled to reduce battery drain).
    _subscriptions.add(
      _player.positionStream.listen((position) {
        if (!mounted) return;
        final now = DateTime.now();
        if (_lastPositionUpdate == null ||
            now.difference(_lastPositionUpdate!) >= _positionUpdateInterval) {
          _lastPositionUpdate = now;

          // Stall detection: if playing but position unchanged for too long
          if (state.status == PlaybackState.playing) {
            if (position == _lastKnownPosition && position != Duration.zero) {
              _stallCheckCount++;
              // After 3 checks (~1.5s) with no progress, attempt recovery
              if (_stallCheckCount >= 3) {
                debugPrint(
                  '[BitPerfect] Playback stall detected, attempting recovery',
                );
                _stallCheckCount = 0;
                _attemptStallRecovery();
              }
            } else {
              _stallCheckCount = 0;
            }
          }
          _lastKnownPosition = position;

          state = state.copyWith(position: position);
        }
      }),
    );

    // Listen to just_audio duration updates.
    _subscriptions.add(
      _player.durationStream.listen((duration) {
        if (mounted) {
          state = state.copyWith(duration: duration ?? Duration.zero);
        }
      }),
    );

    // Listen to just_audio buffered position updates (throttled).
    _subscriptions.add(
      _player.bufferedPositionStream.listen((buffered) {
        if (!mounted) return;
        final now = DateTime.now();
        if (_lastBufferedUpdate == null ||
            now.difference(_lastBufferedUpdate!) >= _bufferedUpdateInterval) {
          _lastBufferedUpdate = now;
          state = state.copyWith(bufferedPosition: buffered);
        }
      }),
    );

    // Listen to just_audio player state changes and map them to our enum.
    _subscriptions.add(
      _player.playerStateStream.listen((playerState) {
        if (!mounted) return;

        final processingState = playerState.processingState;
        final playing = playerState.playing;

        switch (processingState) {
          case ProcessingState.idle:
            // Only transition to idle if we are not in the middle of loading
            // a new track (our own `loading` status takes priority).
            if (state.status != PlaybackState.loading) {
              state = state.copyWith(status: PlaybackState.idle);
            }
            break;
          case ProcessingState.loading:
            state = state.copyWith(status: PlaybackState.loading);
            break;
          case ProcessingState.buffering:
            // Track rebuffer events (buffering while we were playing)
            if (_wasPlayingBeforeBuffer) {
              _rebufferCount++;
            }
            _wasPlayingBeforeBuffer = state.status == PlaybackState.playing;
            state = state.copyWith(status: PlaybackState.buffering);
            break;
          case ProcessingState.ready:
            final newStatus = playing
                ? PlaybackState.playing
                : PlaybackState.paused;
            state = state.copyWith(status: newStatus);
            // Track pause/resume for listening stats
            if (playing && !_wasPlaying) {
              _onResumed();
            } else if (!playing && _wasPlaying) {
              _onPaused();
            }
            break;
          case ProcessingState.completed:
            state = state.copyWith(status: PlaybackState.completed);
            break;
        }
      }),
    );

    // -- Audio session interruption handling ---------------------------------
    _setupAudioSessionListeners();
  }

  /// Sets up listeners for audio interruptions and headphone disconnects.
  void _setupAudioSessionListeners() {
    final manager = _audioSessionManager;
    if (manager == null || !manager.isConfigured) return;

    // Handle audio interruptions (phone calls, other apps)
    _interruptionSubscription = manager.interruptionStream.listen((event) {
      if (!mounted) return;

      if (event.begin) {
        // Interruption started
        _wasPlayingBeforeInterruption = state.status == PlaybackState.playing;
        if (_wasPlayingBeforeInterruption) {
          debugPrint('[BitPerfect] Audio interrupted, pausing playback');
          pause();
        }
      } else {
        // Interruption ended
        if (_wasPlayingBeforeInterruption &&
            event.type != AudioInterruptionType.unknown) {
          debugPrint('[BitPerfect] Interruption ended, resuming playback');
          resume();
        }
        _wasPlayingBeforeInterruption = false;
      }
    });

    // Handle headphone disconnect (becoming noisy)
    _becomingNoisySubscription = manager.becomingNoisyStream.listen((_) {
      if (!mounted) return;
      if (state.status == PlaybackState.playing) {
        debugPrint('[BitPerfect] Headphones disconnected, pausing playback');
        pause();
      }
    });
  }

  // -------------------------------------------------------------------------
  // Public API
  // -------------------------------------------------------------------------

  /// Number of rebuffer events for the current track.
  int get rebufferCount => _rebufferCount;

  /// Plays the given [track] immediately, resolving its stream URL first.
  ///
  /// If the preferred quality is unavailable, automatically falls back through
  /// lower tiers (e.g. HI_RES_LOSSLESS → LOSSLESS → HIGH → LOW).
  ///
  /// This also sets the queue to contain just this single track so the queue
  /// page shows the currently playing track.
  Future<void> play(Track track) async {
    _retryCount = 0;
    _rebufferCount = 0; // Reset rebuffer count on new track
    _stallRecoveryAttempts = 0; // Reset stall recovery attempts on new track
    _wasPlayingBeforeBuffer = false;

    // Set the queue to contain just this track so it appears in the queue page
    _queueNotifier.setQueue([track]);

    state = state.copyWith(
      status: PlaybackState.loading,
      currentTrack: track,
      clearError: true,
      position: Duration.zero,
      duration: Duration(seconds: track.duration),
      bufferedPosition: Duration.zero,
    );

    // Check if track is downloaded locally
    final localPath = await _qualityRef
        .read(downloadsProvider.notifier)
        .getLocalPath(track.id);

    if (localPath != null) {
      debugPrint('[BitPerfect] Playing from local file: $localPath');
      try {
        await _playFromLocalFile(localPath, track);

        // Record to play history.
        _qualityRef.read(historyProvider.notifier).record(track);

        // Start listening stats tracking.
        _startListeningSession(track);

        // Save playback state for resume.
        _savePlaybackState();

        return;
      } catch (e) {
        debugPrint(
          '[BitPerfect] Failed to play local file, falling back to stream: $e',
        );
        // Delete the corrupted/invalid download so we don't keep trying it
        try {
          await _qualityRef.read(downloadsProvider.notifier).delete(track.id);
          debugPrint(
            '[BitPerfect] Deleted invalid download for track ${track.id}',
          );
        } catch (deleteError) {
          debugPrint(
            '[BitPerfect] Failed to delete invalid download: $deleteError',
          );
        }
        // Fall through to streaming
      }
    }

    final preferredTier = _qualityRef.read(qualityPreferenceProvider);
    final manifest = await _resolveWithFallback(track.id, preferredTier);

    if (!mounted || manifest == null) return;

    state = state.copyWith(manifest: manifest);

    try {
      await _setSourceAndPlay(manifest, track);

      // Record to play history.
      _qualityRef.read(historyProvider.notifier).record(track);

      // Start listening stats tracking.
      _startListeningSession(track);

      // Save playback state for resume.
      _savePlaybackState();

      // Trigger sliding-window pre-resolution of upcoming queue items.
      _queueNotifier.preResolveUpcoming();
    } catch (e) {
      if (!mounted) return;
      _setError(e);
    }
  }

  /// Plays audio from a local file path.
  Future<void> _playFromLocalFile(String filePath, Track track) async {
    await _player.setFilePath(filePath);
    _player.play();

    // Update the OS media notification with track metadata.
    _audioHandler.setMediaItemFromTrack(
      title: track.title,
      artist: track.primaryArtist,
      album: track.albumTitle ?? '',
      duration: Duration(seconds: track.duration),
      artUri: track.coverArtId != null
          ? Uri.parse(
              '${ApiConstants.imageBaseUrl}/'
              '${track.coverArtId!.replaceAll('-', '/')}/'
              '${ApiConstants.defaultImageSize}x${ApiConstants.defaultImageSize}.jpg',
            )
          : null,
    );
  }

  /// Plays a specific item from the queue by its [queueId].
  Future<void> playFromQueue(String queueId) async {
    final queue = _queueNotifier.state;
    final index = queue.indexWhere((item) => item.queueId == queueId);
    if (index < 0) return;

    _queueNotifier.setCurrentIndex(index);
    final item = queue[index];

    // If the item already has a valid (non-expired) manifest, use it directly.
    if (item.isResolved && !item.isExpired) {
      _retryCount = 0;
      state = state.copyWith(
        status: PlaybackState.loading,
        currentTrack: item.track,
        manifest: item.manifest,
        clearError: true,
        position: Duration.zero,
        duration: Duration(seconds: item.track.duration),
        bufferedPosition: Duration.zero,
      );

      try {
        await _setSourceAndPlay(item.manifest!, item.track);

        // Start listening stats tracking.
        _startListeningSession(item.track);

        // Save playback state for resume.
        _savePlaybackState();

        _queueNotifier.preResolveUpcoming();
      } catch (e) {
        if (!mounted) return;
        _setError(e);
      }
    } else {
      // Need to resolve the stream URL first.
      await play(item.track);
    }
  }

  /// Pauses playback.
  Future<void> pause() async {
    await _player.pause();
  }

  /// Resumes playback from the current position.
  Future<void> resume() async {
    await _player.play();
  }

  /// Seeks to the given [position] in the current track.
  ///
  /// If seeking fails (e.g., due to network issues or expired URL),
  /// attempts to recover by re-resolving the stream.
  Future<void> seek(Duration position) async {
    try {
      await _player.seek(position);

      // If player stopped after seek, try to resume
      if (_player.playing == false && state.status == PlaybackState.playing) {
        await _player.play();
      }
    } catch (e) {
      debugPrint('[BitPerfect] Seek failed: $e, attempting recovery');

      // Try to recover by re-playing from the seek position
      final track = state.currentTrack;
      if (track != null && mounted) {
        await _recoverPlayback(track, position);
      }
    }
  }

  /// Attempts to recover playback after a failure.
  Future<void> _recoverPlayback(Track track, Duration position) async {
    try {
      final tier = _qualityRef.read(qualityPreferenceProvider);
      final manifest = await _repository.reResolve(track.id, tier.apiValue);

      if (!mounted) return;

      state = state.copyWith(manifest: manifest);
      await _player.setAudioSource(AudioSource.uri(Uri.parse(manifest.url)));
      await _player.seek(position);
      _player.play();

      // Recovery successful, reset stall attempts counter
      _stallRecoveryAttempts = 0;
    } catch (e) {
      if (mounted) {
        _setError('Playback recovery failed. Please try again.');
      }
    }
  }

  /// Attempts to recover from a playback stall (UI playing but no audio).
  Future<void> _attemptStallRecovery() async {
    final track = state.currentTrack;
    final position = state.position;

    if (track == null || !mounted) return;

    // Check if we've exceeded retry limit
    _stallRecoveryAttempts++;
    if (_stallRecoveryAttempts > _maxStallRecoveryAttempts) {
      debugPrint('[BitPerfect] Max stall recovery attempts reached');
      _setError(
        'Playback stalled. Please check your connection and try again.',
      );
      _stallRecoveryAttempts = 0;
      return;
    }

    debugPrint(
      '[BitPerfect] Stall recovery attempt $_stallRecoveryAttempts/$_maxStallRecoveryAttempts',
    );

    // First try: just call play() again
    try {
      await _player.play();

      // Wait a moment and check if we're making progress
      await Future.delayed(const Duration(milliseconds: 500));
      if (_player.position == position) {
        // Still stalled, try full recovery
        debugPrint('[BitPerfect] Simple play() failed, doing full recovery');
        await _recoverPlayback(track, position);
      } else {
        // Recovery successful, reset attempts counter
        _stallRecoveryAttempts = 0;
      }
    } catch (e) {
      debugPrint('[BitPerfect] Stall recovery failed: $e');
      await _recoverPlayback(track, position);
    }
  }

  /// Stops playback and resets the player state.
  Future<void> stop() async {
    await _player.stop();
    state = PlayerState.initial;
  }

  /// Advances to the next track in the queue.
  void skipToNext() {
    final queue = _queueNotifier.state;
    final currentIdx = _queueNotifier.currentIndex;

    if (currentIdx < queue.length - 1) {
      final nextItem = queue[currentIdx + 1];
      _queueNotifier.setCurrentIndex(currentIdx + 1);
      playFromQueue(nextItem.queueId);
    }
  }

  /// Goes to the previous track in the queue.
  ///
  /// If the current position is past 3 seconds, restarts the current track
  /// instead of going back.
  void skipToPrevious() {
    if (_player.position.inSeconds > 3) {
      _player.seek(Duration.zero);
      return;
    }

    final currentIdx = _queueNotifier.currentIndex;
    if (currentIdx > 0) {
      final prevItem = _queueNotifier.state[currentIdx - 1];
      _queueNotifier.setCurrentIndex(currentIdx - 1);
      playFromQueue(prevItem.queueId);
    } else {
      _player.seek(Duration.zero);
    }
  }

  // -------------------------------------------------------------------------
  // Private helpers
  // -------------------------------------------------------------------------

  /// Attempts to resolve a stream URL at [tier], falling back to lower tiers
  /// if the preferred quality is unavailable (unless force quality is enabled).
  ///
  /// If WiFi-only for lossless is enabled and the user is on mobile data,
  /// lossless qualities are automatically downgraded to High.
  ///
  /// Returns the resolved manifest, or `null` if resolution fails (in which
  /// case the player state is set to error).
  Future<StreamManifest?> _resolveWithFallback(
    int trackId,
    QualityTier tier,
  ) async {
    final forceQuality = _qualityRef.read(forceQualityProvider);
    final wifiOnlyLossless = _qualityRef.read(wifiOnlyLosslessProvider);

    // Check if we should downgrade lossless on mobile data
    QualityTier effectiveTier = tier;
    if (wifiOnlyLossless && tier.isLossless) {
      final isOnWifi = await _isOnWifi();
      if (!isOnWifi) {
        effectiveTier = QualityTier.high;
        // Inform user about the downgrade (non-blocking)
        if (mounted) {
          state = state.copyWith(
            errorMessage:
                'Using High quality on mobile data (WiFi-only for lossless enabled)',
          );
        }
      }
    }

    QualityTier? current = effectiveTier;

    while (current != null) {
      try {
        final manifest = await _repository.resolveStreamUrl(
          trackId,
          current.apiValue,
        );
        if (!mounted) return null;

        // If we fell back, inform the user via the error message field
        // (non-blocking — status stays as loading/playing).
        if (current != tier) {
          state = state.copyWith(
            errorMessage:
                '${tier.label} unavailable — playing in ${current.label}',
          );
        }
        return manifest;
      } catch (e) {
        // If force quality is enabled, don't fall back - show error immediately
        if (forceQuality) {
          if (mounted) {
            _setError('${tier.label} quality unavailable for this track');
          }
          return null;
        }

        // If this tier failed, try the next lower one.
        final fallback = current.fallbackTier;
        if (fallback != null) {
          current = fallback;
          continue;
        }

        // All tiers exhausted.
        if (mounted) {
          _setError(e);
        }
        return null;
      }
    }
    return null;
  }

  /// Sets the audio source from the manifest and starts playback.
  Future<void> _setSourceAndPlay(StreamManifest manifest, Track track) async {
    try {
      await _player.setAudioSource(AudioSource.uri(Uri.parse(manifest.url)));
      _player.play();

      // Update the OS media notification with track metadata.
      _audioHandler.setMediaItemFromTrack(
        title: track.title,
        artist: track.primaryArtist,
        album: track.albumTitle ?? '',
        duration: Duration(seconds: track.duration),
        artUri: track.coverArtId != null
            ? Uri.parse(
                '${ApiConstants.imageBaseUrl}/'
                '${track.coverArtId!.replaceAll('-', '/')}/'
                '${ApiConstants.defaultImageSize}x${ApiConstants.defaultImageSize}.jpg',
              )
            : null,
      );
    } on PlayerException catch (e) {
      // Handle 403 errors by re-resolving the stream URL.
      if (e.toString().contains('403') && _retryCount < _maxRetries) {
        _retryCount++;
        await _handleForbiddenError(track);
      } else {
        rethrow;
      }
    } catch (e) {
      // Also catch generic exceptions that may wrap HTTP errors.
      if (e.toString().contains('403') && _retryCount < _maxRetries) {
        _retryCount++;
        await _handleForbiddenError(track);
      } else {
        rethrow;
      }
    }
  }

  /// Re-resolves the stream URL after a 403 and retries playback.
  ///
  /// First tries a fresh resolve at the same quality. If that also fails,
  /// falls back through lower quality tiers.
  Future<void> _handleForbiddenError(Track track) async {
    try {
      final tier = _qualityRef.read(qualityPreferenceProvider);
      // Force a fresh resolve (bypasses cache).
      final manifest = await _repository.reResolve(track.id, tier.apiValue);

      if (!mounted) return;

      state = state.copyWith(manifest: manifest);
      await _setSourceAndPlay(manifest, track);
    } catch (e) {
      // Same-tier re-resolve failed — try falling back to a lower tier.
      final tier = _qualityRef.read(qualityPreferenceProvider);
      final fallback = tier.fallbackTier;
      if (fallback != null) {
        final manifest = await _resolveWithFallback(track.id, fallback);
        if (!mounted || manifest == null) return;

        state = state.copyWith(manifest: manifest);
        try {
          await _setSourceAndPlay(manifest, track);
        } catch (e2) {
          if (!mounted) return;
          _setError(e2);
        }
      } else {
        if (!mounted) return;
        _setError(e);
      }
    }
  }

  /// Called by the audio handler when the current track finishes playing.
  void _onPlaybackCompleted() {
    if (!mounted) return;

    // Notify sleep timer of track end (for "end of track" mode).
    final sleepTimer = _qualityRef.read(sleepTimerProvider);
    if (sleepTimer.mode == SleepTimerMode.endOfTrack) {
      _qualityRef.read(sleepTimerProvider.notifier).onTrackEnded();
      return; // The timer callback will pause playback.
    }

    final repeat = _qualityRef.read(repeatModeProvider);

    // Repeat One: seek to start and replay the same track.
    if (repeat == RepeatMode.one) {
      _player.seek(Duration.zero);
      _player.play();
      return;
    }

    final queue = _queueNotifier.state;
    final currentIdx = _queueNotifier.currentIndex;

    // Auto-advance to the next track in the queue.
    if (currentIdx < queue.length - 1) {
      skipToNext();
    } else if (repeat == RepeatMode.all && queue.isNotEmpty) {
      // Repeat All: wrap around to the first track.
      _queueNotifier.setCurrentIndex(0);
      playFromQueue(queue.first.queueId);
    } else if (_qualityRef.read(autoplayEnabledProvider) &&
        state.currentTrack != null) {
      // Auto-play: fetch recommendations and continue.
      _fetchAndPlayRecommendations(state.currentTrack!.id);
    } else {
      state = state.copyWith(status: PlaybackState.completed);
    }
  }

  /// Fetches recommendations for the given track and enqueues them.
  Future<void> _fetchAndPlayRecommendations(int trackId) async {
    try {
      final datasource = _qualityRef.read(recommendationsDatasourceProvider);
      final tracks = await datasource.fetchRecommendations(trackId);
      if (!mounted || tracks.isEmpty) {
        state = state.copyWith(status: PlaybackState.completed);
        return;
      }
      _queueNotifier.playAll(tracks);
      playFromQueue(_queueNotifier.state.first.queueId);
    } catch (e) {
      debugPrint('[BitPerfect] Failed to fetch recommendations: $e');
      if (mounted) {
        state = state.copyWith(status: PlaybackState.completed);
      }
    }
  }

  // -------------------------------------------------------------------------
  // Listening stats tracking
  // -------------------------------------------------------------------------

  /// Starts tracking a new listening session for the given track.
  void _startListeningSession(Track track) {
    // Record the previous track's listening session if there was one
    _recordListeningSession();

    _trackBeingListened = track;
    _trackStartTime = DateTime.now();
    _accumulatedListenedSeconds = 0;
    _wasPlaying = true;
  }

  /// Records the current listening session to stats storage.
  ///
  /// Called when:
  /// - Track changes
  /// - Playback stops
  /// - App goes to background (handled by dispose)
  void _recordListeningSession() {
    final track = _trackBeingListened;
    if (track == null || _trackStartTime == null) return;

    // Calculate listened time
    final now = DateTime.now();
    if (_wasPlaying) {
      final sessionSeconds = now.difference(_trackStartTime!).inSeconds;
      _accumulatedListenedSeconds += sessionSeconds;
    }

    // Only record if listened for at least 5 seconds
    if (_accumulatedListenedSeconds < 5) {
      _trackBeingListened = null;
      _trackStartTime = null;
      _accumulatedListenedSeconds = 0;
      return;
    }

    // Create and save the listening record
    final record = ListeningRecord.fromPlaySession(
      trackId: track.id,
      trackTitle: track.title,
      artistId: track.artists.isNotEmpty ? track.artists.first.id : 0,
      artistName: track.primaryArtist,
      albumId: track.albumId,
      albumTitle: track.albumTitle,
      durationSeconds: track.duration,
      listenedSeconds: _accumulatedListenedSeconds,
    );

    _qualityRef.read(listeningStatsRepositoryProvider).record(record);

    // Reset tracking state
    _trackBeingListened = null;
    _trackStartTime = null;
    _accumulatedListenedSeconds = 0;
  }

  /// Called when playback is paused to accumulate listened time.
  void _onPaused() {
    if (_wasPlaying && _trackStartTime != null) {
      final now = DateTime.now();
      _accumulatedListenedSeconds += now.difference(_trackStartTime!).inSeconds;
      _trackStartTime = now; // Reset for next resume
    }
    _wasPlaying = false;
  }

  /// Called when playback resumes.
  void _onResumed() {
    _trackStartTime = DateTime.now();
    _wasPlaying = true;
  }

  // -------------------------------------------------------------------------
  // Playback state persistence
  // -------------------------------------------------------------------------

  /// Saves the current playback state for resume on app restart (debounced).
  ///
  /// Debouncing prevents excessive disk writes during rapid track changes.
  void _savePlaybackState() {
    _saveStateDebounceTimer?.cancel();
    _saveStateDebounceTimer = Timer(const Duration(milliseconds: 500), () {
      _savePlaybackStateImmediate();
    });
  }

  /// Immediately saves playback state (used on dispose).
  void _savePlaybackStateImmediate() {
    final track = state.currentTrack;
    if (track == null) return;

    final prefs = _qualityRef.read(preferencesServiceProvider);
    prefs.setLastTrackId(track.id);
    prefs.setLastPositionMs(state.position.inMilliseconds);

    // Save queue state
    final queue = _queueNotifier.state;
    if (queue.isNotEmpty) {
      final trackIds = queue.map((item) => item.track.toJson()).toList();
      prefs.setLastQueue(jsonEncode(trackIds));
      prefs.setLastQueueIndex(_queueNotifier.currentIndex);
    }
  }

  /// Checks if the device is currently connected to WiFi.
  Future<bool> _isOnWifi() async {
    try {
      final connectivity = _qualityRef.read(connectivityProvider);
      final result = await connectivity.checkConnectivity();
      final isWifi =
          result.contains(ConnectivityResult.wifi) ||
          result.contains(ConnectivityResult.ethernet);
      debugPrint('[BitPerfect] Connectivity check: $result, isWifi: $isWifi');
      return isWifi;
    } catch (e) {
      // If we can't determine connectivity, assume WiFi to avoid blocking
      debugPrint('[BitPerfect] Connectivity check failed: $e, assuming WiFi');
      return true;
    }
  }

  /// Converts an error into a user-facing message.
  String _friendlyError(Object error) {
    final msg = error.toString();
    if (msg.contains('AllServersDownException')) {
      return 'Unable to reach the server. Please check your connection.';
    }
    if (msg.contains('SocketException') || msg.contains('NetworkException')) {
      return 'Network error. Please check your internet connection.';
    }
    if (msg.contains('403')) {
      return 'Stream URL expired. Please try again.';
    }
    if (msg.contains('ManifestDecodeException')) {
      return 'Could not decode stream information. Try a different quality.';
    }
    return 'Something went wrong. Please try again.';
  }

  @override
  void dispose() {
    // Cancel audio session subscriptions
    _interruptionSubscription?.cancel();
    _becomingNoisySubscription?.cancel();

    // Cancel timers
    _saveStateDebounceTimer?.cancel();
    _stallDetectionTimer?.cancel();

    // Record final listening session before disposing
    _recordListeningSession();

    // Save final playback state immediately (no debounce on dispose)
    _savePlaybackStateImmediate();

    for (final sub in _subscriptions) {
      sub.cancel();
    }
    _subscriptions.clear();

    // Close the error stream controller
    _errorStreamController.close();

    super.dispose();
  }
}

// ---------------------------------------------------------------------------
// QueueNotifier
// ---------------------------------------------------------------------------

/// Manages the playback queue, including adding, removing, reordering tracks,
/// and pre-resolving upcoming stream URLs using a sliding window.
///
/// When the currently playing track starts, the next [_preResolveWindow] items
/// in the queue have their stream URLs resolved in the background so that
/// track transitions are seamless.
class QueueNotifier extends StateNotifier<List<QueueItem>> {
  QueueNotifier({
    required StreamRepositoryImpl repository,
    required Ref qualityRef,
  }) : _repository = repository,
       _qualityRef = qualityRef,
       super([]);

  final StreamRepositoryImpl _repository;
  final Ref _qualityRef;

  /// Index of the currently playing item in the queue.
  int _currentIndex = 0;

  /// The number of upcoming tracks to pre-resolve stream URLs for.
  static const int _preResolveWindow = 2;

  /// Original (unshuffled) queue order, stored when shuffle is enabled.
  List<QueueItem>? _originalOrder;

  /// Index of the currently playing item.
  int get currentIndex => _currentIndex;

  // -------------------------------------------------------------------------
  // Public API
  // -------------------------------------------------------------------------

  /// Adds a track to the end of the queue.
  void addToQueue(Track track) {
    state = [...state, QueueItem(track: track)];
  }

  /// Sets the queue to contain exactly the given tracks, replacing any existing queue.
  /// This is used when playing a single track to ensure it appears in the queue.
  void setQueue(List<Track> tracks) {
    _currentIndex = 0;
    _originalOrder = null; // Clear shuffle state
    state = tracks.map((t) => QueueItem(track: t)).toList();
  }

  /// Inserts a track immediately after the currently playing item so it
  /// plays next.
  void playNext(Track track) {
    final newItem = QueueItem(track: track);
    final insertIndex = _currentIndex + 1;

    if (insertIndex >= state.length) {
      state = [...state, newItem];
    } else {
      final newQueue = List<QueueItem>.from(state);
      newQueue.insert(insertIndex, newItem);
      state = newQueue;
    }
  }

  /// Removes the item with the given [queueId] from the queue.
  void removeFromQueue(String queueId) {
    final index = state.indexWhere((item) => item.queueId == queueId);
    if (index < 0) return;

    final newQueue = List<QueueItem>.from(state);
    newQueue.removeAt(index);

    // Adjust the current index if a preceding item was removed.
    if (index < _currentIndex) {
      _currentIndex = max(0, _currentIndex - 1);
    } else if (index == _currentIndex && _currentIndex >= newQueue.length) {
      _currentIndex = max(0, newQueue.length - 1);
    }

    state = newQueue;
  }

  /// Reorders an item from [oldIndex] to [newIndex].
  void reorder(int oldIndex, int newIndex) {
    if (oldIndex == newIndex) return;
    if (oldIndex < 0 || oldIndex >= state.length) return;
    if (newIndex < 0 || newIndex > state.length) return;

    final newQueue = List<QueueItem>.from(state);
    final item = newQueue.removeAt(oldIndex);

    // Adjust newIndex after removal.
    final adjustedIndex = newIndex > oldIndex ? newIndex - 1 : newIndex;
    newQueue.insert(adjustedIndex, item);

    // Track the current item through the reorder.
    if (oldIndex == _currentIndex) {
      _currentIndex = adjustedIndex;
    } else if (oldIndex < _currentIndex && adjustedIndex >= _currentIndex) {
      _currentIndex--;
    } else if (oldIndex > _currentIndex && adjustedIndex <= _currentIndex) {
      _currentIndex++;
    }

    state = newQueue;
  }

  /// Removes all items from the queue and resets the current index.
  void clearQueue() {
    _currentIndex = 0;
    state = [];
  }

  /// Replaces the queue with the given list of [tracks] and resets the
  /// current index to the beginning.
  ///
  /// If [shuffle] is `true`, the tracks are shuffled before being added.
  void playAll(List<Track> tracks, {bool shuffle = false}) {
    List<Track> ordered = List.from(tracks);
    if (shuffle) {
      ordered.shuffle();
    }

    _currentIndex = 0;
    state = ordered.map((t) => QueueItem(track: t)).toList();
  }

  /// Sets the current index directly. Called by [PlayerNotifier] when
  /// advancing through the queue.
  void setCurrentIndex(int index) {
    if (index >= 0 && index < state.length) {
      _currentIndex = index;
    }
  }

  /// Enables shuffle mode: saves original order, then shuffles the queue
  /// items after the current track.
  void enableShuffle() {
    if (state.isEmpty) return;
    _originalOrder = List.from(state);

    final current = state[_currentIndex];
    final remaining = List<QueueItem>.from(state)
      ..removeAt(_currentIndex)
      ..shuffle();

    state = [current, ...remaining];
    _currentIndex = 0;
  }

  /// Disables shuffle mode: restores the original queue order, keeping the
  /// currently playing track's position.
  void disableShuffle() {
    if (_originalOrder == null || state.isEmpty) return;

    final currentItem = state[_currentIndex];
    state = List.from(_originalOrder!);

    // Find the current track in the restored order.
    final idx = state.indexWhere((item) => item.queueId == currentItem.queueId);
    _currentIndex = idx >= 0 ? idx : 0;
    _originalOrder = null;
  }

  // -------------------------------------------------------------------------
  // Sliding-window pre-resolution
  // -------------------------------------------------------------------------

  /// Pre-resolves stream URLs for the next [_preResolveWindow] items after
  /// the currently playing track.
  ///
  /// This is a best-effort background operation. Errors are silently ignored
  /// because the URLs will be resolved on-demand when the track starts.
  void preResolveUpcoming() {
    final quality = _qualityRef.read(qualityPreferenceProvider).apiValue;
    final startIndex = _currentIndex + 1;
    final endIndex = min(startIndex + _preResolveWindow, state.length);

    for (int i = startIndex; i < endIndex; i++) {
      final item = state[i];
      if (item.isResolved && !item.isExpired) continue;

      // Fire and forget — pre-resolution is best-effort.
      _resolveItem(i, quality);
    }
  }

  /// Resolves the stream URL for the queue item at [index] and updates
  /// the queue state with the manifest.
  Future<void> _resolveItem(int index, String quality) async {
    try {
      final item = state[index];
      final manifest = await _repository.resolveStreamUrl(
        item.track.id,
        quality,
      );

      // Only update if the item is still at the same index and the queue
      // has not been modified while we were awaiting.
      if (mounted &&
          index < state.length &&
          state[index].queueId == item.queueId) {
        final newQueue = List<QueueItem>.from(state);
        newQueue[index] = item.copyWith(manifest: manifest);
        state = newQueue;
      }
    } catch (e) {
      // Pre-resolution is best-effort. Log for debugging but don't block.
      debugPrint('[BitPerfect] Pre-resolution failed for queue item: $e');
    }
  }
}
