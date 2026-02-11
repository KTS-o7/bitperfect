// lib/core/audio/audio_session_manager.dart
import 'dart:async';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';

/// Manages audio session configuration and provides streams for
/// audio interruptions and headphone disconnections.
///
/// This class ensures the app properly handles:
/// - Phone call interruptions (pause and optionally resume)
/// - Other apps playing audio (duck or pause)
/// - Headphone disconnections (pause playback)
class AudioSessionManager {
  AudioSessionManager();

  AudioSession? _session;
  bool _isConfigured = false;

  /// Stream of audio interruption events (phone calls, other apps).
  Stream<AudioInterruptionEvent> get interruptionStream =>
      _session?.interruptionEventStream ?? const Stream.empty();

  /// Stream of "becoming noisy" events (headphone disconnect).
  Stream<void> get becomingNoisyStream =>
      _session?.becomingNoisyEventStream ?? const Stream.empty();

  /// Whether the audio session has been configured.
  bool get isConfigured => _isConfigured;

  /// Configures the audio session for music playback.
  ///
  /// This should be called once during app initialization, after
  /// AudioService.init() completes.
  Future<void> configure() async {
    if (_isConfigured) return;

    try {
      _session = await AudioSession.instance;

      await _session!.configure(
        const AudioSessionConfiguration(
          avAudioSessionCategory: AVAudioSessionCategory.playback,
          avAudioSessionCategoryOptions:
              AVAudioSessionCategoryOptions.duckOthers,
          avAudioSessionMode: AVAudioSessionMode.defaultMode,
          avAudioSessionRouteSharingPolicy:
              AVAudioSessionRouteSharingPolicy.defaultPolicy,
          avAudioSessionSetActiveOptions: AVAudioSessionSetActiveOptions.none,
          androidAudioAttributes: AndroidAudioAttributes(
            contentType: AndroidAudioContentType.music,
            flags: AndroidAudioFlags.none,
            usage: AndroidAudioUsage.media,
          ),
          androidAudioFocusGainType: AndroidAudioFocusGainType.gain,
          androidWillPauseWhenDucked: false,
        ),
      );

      _isConfigured = true;
      debugPrint('[BitPerfect] Audio session configured successfully');
    } catch (e, stack) {
      debugPrint('[BitPerfect] Failed to configure audio session: $e');
      debugPrint('[BitPerfect] Stack: $stack');
      // Continue without audio session - basic playback will still work
    }
  }

  /// Activates the audio session (call before starting playback).
  Future<bool> activate() async {
    if (_session == null) return false;
    try {
      return await _session!.setActive(true);
    } catch (e) {
      debugPrint('[BitPerfect] Failed to activate audio session: $e');
      return false;
    }
  }

  /// Deactivates the audio session (call when playback stops).
  Future<void> deactivate() async {
    if (_session == null) return;
    try {
      await _session!.setActive(false);
    } catch (e) {
      debugPrint('[BitPerfect] Failed to deactivate audio session: $e');
    }
  }

  /// Disposes of the manager (no-op currently, but for future use).
  void dispose() {
    // AudioSession is a singleton, so we don't dispose it
    _session = null;
    _isConfigured = false;
  }
}
