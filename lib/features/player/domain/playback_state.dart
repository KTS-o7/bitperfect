import 'package:bitperfect/features/player/domain/stream_manifest.dart';
import 'package:bitperfect/features/search/domain/track.dart';

/// The discrete states the audio player can be in.
enum PlaybackState {
  /// No track loaded; player is inactive.
  idle,

  /// A stream URL is being resolved or the audio source is being prepared.
  loading,

  /// The audio player is buffering data before it can resume playback.
  buffering,

  /// Audio is actively playing.
  playing,

  /// Playback is paused by the user.
  paused,

  /// An error occurred (e.g. stream URL expired, network failure).
  error,

  /// The current track has finished playing.
  completed,
}

/// Immutable snapshot of the player's full state at a point in time.
///
/// Widgets observe this via Riverpod to render the player UI.
class PlayerState {
  const PlayerState({
    required this.status,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.bufferedPosition = Duration.zero,
    this.currentTrack,
    this.manifest,
    this.errorMessage,
  });

  /// Current playback status.
  final PlaybackState status;

  /// Current playback position within the track.
  final Duration position;

  /// Total duration of the current track (from the audio player, not the API).
  final Duration duration;

  /// How far the audio buffer has been filled.
  final Duration bufferedPosition;

  /// The track that is currently loaded / playing, or `null` if idle.
  final Track? currentTrack;

  /// The resolved stream manifest for the current track.
  final StreamManifest? manifest;

  /// Human-readable error message when [status] is [PlaybackState.error].
  final String? errorMessage;

  // ---------------------------------------------------------------------------
  // Computed helpers
  // ---------------------------------------------------------------------------

  /// Playback progress as a value between 0.0 and 1.0.
  double get progress =>
      duration.inMilliseconds > 0
          ? position.inMilliseconds / duration.inMilliseconds
          : 0.0;

  /// Buffer progress as a value between 0.0 and 1.0.
  double get bufferProgress =>
      duration.inMilliseconds > 0
          ? bufferedPosition.inMilliseconds / duration.inMilliseconds
          : 0.0;

  /// Whether the player has a track loaded (regardless of play/pause state).
  bool get hasTrack => currentTrack != null;

  /// Whether audio is actively outputting sound.
  bool get isPlaying => status == PlaybackState.playing;

  // ---------------------------------------------------------------------------
  // Copy-with
  // ---------------------------------------------------------------------------

  /// Returns a copy of this state with the given fields replaced.
  PlayerState copyWith({
    PlaybackState? status,
    Duration? position,
    Duration? duration,
    Duration? bufferedPosition,
    Track? currentTrack,
    StreamManifest? manifest,
    String? errorMessage,
    bool clearError = false,
    bool clearTrack = false,
    bool clearManifest = false,
  }) {
    return PlayerState(
      status: status ?? this.status,
      position: position ?? this.position,
      duration: duration ?? this.duration,
      bufferedPosition: bufferedPosition ?? this.bufferedPosition,
      currentTrack: clearTrack ? null : (currentTrack ?? this.currentTrack),
      manifest: clearManifest ? null : (manifest ?? this.manifest),
      errorMessage:
          clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  // ---------------------------------------------------------------------------
  // Initial state constant
  // ---------------------------------------------------------------------------

  /// The default idle state used when the app first launches.
  static const initial = PlayerState(
    status: PlaybackState.idle,
    position: Duration.zero,
    duration: Duration.zero,
    bufferedPosition: Duration.zero,
  );

  // ---------------------------------------------------------------------------
  // Debugging
  // ---------------------------------------------------------------------------

  @override
  String toString() =>
      'PlayerState(status: $status, '
      'position: ${position.inSeconds}s / ${duration.inSeconds}s, '
      'track: ${currentTrack?.title ?? 'none'})';
}
