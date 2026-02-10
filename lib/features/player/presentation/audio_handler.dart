import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';

/// Bridges [just_audio]'s [AudioPlayer] with [audio_service]'s notification
/// and media session system.
///
/// This handler translates play/pause/seek/skip commands from the OS media
/// controls into the corresponding [AudioPlayer] calls, and continuously
/// maps the player's event streams into the [PlaybackState] and [MediaItem]
/// broadcasts that `audio_service` expects.
class BitPerfectAudioHandler extends BaseAudioHandler
    with SeekHandler, QueueHandler {
  BitPerfectAudioHandler(this._player) {
    _listenToPlayerState();
    _listenToDuration();
  }

  final AudioPlayer _player;

  /// External callback invoked when the current track ends and the player
  /// should advance to the next item. Set by the [PlayerNotifier].
  void Function()? onPlaybackCompleted;

  /// External callback invoked when a skip-to-next command is received from
  /// the OS media controls.
  void Function()? onSkipToNext;

  /// External callback invoked when a skip-to-previous command is received
  /// from the OS media controls.
  void Function()? onSkipToPrevious;

  // -----------------------------------------------------------------------
  // Subscriptions
  // -----------------------------------------------------------------------

  final List<StreamSubscription<dynamic>> _subscriptions = [];

  // -----------------------------------------------------------------------
  // Player event listeners -> audio_service PlaybackState
  // -----------------------------------------------------------------------

  void _listenToPlayerState() {
    _subscriptions.add(
      _player.playerStateStream.listen((playerState) {
        final playing = playerState.playing;
        final processingState = playerState.processingState;

        // Map just_audio processing states to audio_service states.
        final AudioProcessingState audioProcessingState;
        switch (processingState) {
          case ProcessingState.idle:
            audioProcessingState = AudioProcessingState.idle;
            break;
          case ProcessingState.loading:
            audioProcessingState = AudioProcessingState.loading;
            break;
          case ProcessingState.buffering:
            audioProcessingState = AudioProcessingState.buffering;
            break;
          case ProcessingState.ready:
            audioProcessingState = AudioProcessingState.ready;
            break;
          case ProcessingState.completed:
            audioProcessingState = AudioProcessingState.completed;
            // Notify the player notifier so it can auto-advance.
            onPlaybackCompleted?.call();
            break;
        }

        playbackState.add(
          playbackState.value.copyWith(
            controls: [
              MediaControl.skipToPrevious,
              if (playing) MediaControl.pause else MediaControl.play,
              MediaControl.stop,
              MediaControl.skipToNext,
            ],
            systemActions: const {
              MediaAction.seek,
              MediaAction.seekForward,
              MediaAction.seekBackward,
            },
            androidCompactActionIndices: const [0, 1, 3],
            processingState: audioProcessingState,
            playing: playing,
            updatePosition: _player.position,
            bufferedPosition: _player.bufferedPosition,
            speed: _player.speed,
            queueIndex: 0,
          ),
        );
      }),
    );
  }

  void _listenToDuration() {
    _subscriptions.add(
      _player.durationStream.listen((duration) {
        final currentItem = mediaItem.value;
        if (currentItem != null && duration != null) {
          // Update the media item with the real duration from the decoder.
          mediaItem.add(currentItem.copyWith(duration: duration));
        }
      }),
    );
  }

  // -----------------------------------------------------------------------
  // Update the media notification with track info
  // -----------------------------------------------------------------------

  /// Sets the media item displayed in the OS notification / media session.
  void setMediaItemFromTrack({
    required String title,
    required String artist,
    required String album,
    Duration? duration,
    Uri? artUri,
  }) {
    final item = MediaItem(
      id: title, // Unique enough for notification purposes.
      title: title,
      artist: artist,
      album: album,
      duration: duration,
      artUri: artUri,
    );
    mediaItem.add(item);
  }

  // -----------------------------------------------------------------------
  // Transport controls — called by audio_service from OS media controls
  // -----------------------------------------------------------------------

  @override
  Future<void> play() => _player.play();

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> stop() async {
    await _player.stop();
    // Broadcast the idle state after stopping.
    playbackState.add(
      playbackState.value.copyWith(
        processingState: AudioProcessingState.idle,
        playing: false,
      ),
    );
    return super.stop();
  }

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> skipToNext() async {
    onSkipToNext?.call();
  }

  @override
  Future<void> skipToPrevious() async {
    // If we're past 3 seconds, restart the current track instead of going back.
    if (_player.position.inSeconds > 3) {
      await _player.seek(Duration.zero);
    } else {
      onSkipToPrevious?.call();
    }
  }

  /// External callback invoked when shuffle mode is toggled from OS controls.
  void Function(bool enabled)? onShuffleModeChanged;

  /// External callback invoked when repeat mode is changed from OS controls.
  void Function(AudioServiceRepeatMode mode)? onRepeatModeChanged;

  @override
  Future<void> setShuffleMode(AudioServiceShuffleMode shuffleMode) async {
    final enabled = shuffleMode == AudioServiceShuffleMode.all;
    onShuffleModeChanged?.call(enabled);
  }

  @override
  Future<void> setRepeatMode(AudioServiceRepeatMode repeatMode) async {
    onRepeatModeChanged?.call(repeatMode);
  }

  // -----------------------------------------------------------------------
  // Cleanup
  // -----------------------------------------------------------------------

  /// Disposes all stream subscriptions. Call this when the handler is no
  /// longer needed.
  Future<void> dispose() async {
    for (final sub in _subscriptions) {
      await sub.cancel();
    }
    _subscriptions.clear();
  }
}
