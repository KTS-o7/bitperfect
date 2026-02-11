import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bitperfect/app.dart';
import 'package:bitperfect/core/audio/audio_session_manager.dart';
import 'package:bitperfect/core/lifecycle/app_lifecycle_observer.dart';
import 'package:bitperfect/core/storage/preferences_service.dart';
import 'package:bitperfect/features/player/presentation/audio_handler.dart';
import 'package:bitperfect/features/player/presentation/audio_player_provider.dart';
import 'package:bitperfect/features/stats/data/listening_record.dart';
import 'package:bitperfect/features/playlists/data/playlist.dart';
import 'package:bitperfect/features/downloads/data/download_record.dart';

/// Provider for the PreferencesService, available app-wide.
final preferencesServiceProvider = Provider<PreferencesService>((ref) {
  throw UnimplementedError('Must be overridden at startup');
});

/// Converts a string repeat mode from preferences to the enum.
RepeatMode _repeatModeFromString(String mode) {
  return switch (mode) {
    'all' => RepeatMode.all,
    'one' => RepeatMode.one,
    _ => RepeatMode.off,
  };
}

void main() {
  runZonedGuarded(
    () async {
      WidgetsFlutterBinding.ensureInitialized();

      // -- Hive (local storage) initialization --------------------------------
      await Hive.initFlutter();

      // Register Hive type adapters
      Hive.registerAdapter(ListeningRecordAdapter());
      Hive.registerAdapter(AggregatedDayStatsAdapter());
      Hive.registerAdapter(PlaylistAdapter());
      Hive.registerAdapter(DownloadRecordAdapter());
      Hive.registerAdapter(DownloadStatusAdapter());

      // -- SharedPreferences initialization -----------------------------------
      final sharedPrefs = await SharedPreferences.getInstance();
      final prefsService = PreferencesService(sharedPrefs);

      // -- Audio Service initialization (for background playback) -------------
      final bufferSeconds = prefsService.bufferDurationSeconds;
      final bufferDuration = Duration(seconds: bufferSeconds);

      final audioPlayer = AudioPlayer(
        audioLoadConfiguration: AudioLoadConfiguration(
          androidLoadControl: AndroidLoadControl(
            minBufferDuration: Duration(
              seconds: (bufferSeconds * 0.5).round().clamp(2, 30),
            ),
            maxBufferDuration: bufferDuration,
            bufferForPlaybackDuration: Duration(
              seconds: (bufferSeconds * 0.1).round().clamp(1, 5),
            ),
            bufferForPlaybackAfterRebufferDuration: Duration(
              seconds: (bufferSeconds * 0.2).round().clamp(2, 10),
            ),
            prioritizeTimeOverSizeThresholds: true,
          ),
          darwinLoadControl: DarwinLoadControl(
            preferredForwardBufferDuration: bufferDuration,
          ),
        ),
      );

      BitPerfectAudioHandler audioHandler;
      try {
        debugPrint('[BitPerfect] Initializing AudioService...');
        audioHandler = await AudioService.init<BitPerfectAudioHandler>(
          builder: () => BitPerfectAudioHandler(audioPlayer),
          config: AudioServiceConfig(
            androidNotificationChannelId: 'com.bitperfect.bitperfect.audio',
            androidNotificationChannelName: 'BitPerfect Audio',
            androidNotificationOngoing: false,
            androidStopForegroundOnPause: false,
            androidShowNotificationBadge: true,
            notificationColor: const Color(0xFF6750A4),
          ),
        );
        debugPrint('[BitPerfect] AudioService initialized successfully');
      } catch (e, stack) {
        debugPrint('[BitPerfect] AudioService.init failed: $e');
        debugPrint('[BitPerfect] Stack: $stack');
        // Fallback: create handler without AudioService (no background playback)
        audioHandler = BitPerfectAudioHandler(audioPlayer);
      }

      // -- Audio Session configuration (for interruptions) -------------------
      final audioSessionManager = AudioSessionManager();
      await audioSessionManager.configure();

      // -- App lifecycle observer for saving state on background ------------
      late AppLifecycleObserver lifecycleObserver;
      lifecycleObserver = AppLifecycleObserver(
        onPaused: () {
          debugPrint('[BitPerfect] App paused, saving state');
          // PlayerNotifier will save state via its own mechanisms
        },
        onDetached: () {
          debugPrint('[BitPerfect] App detached, cleaning up');
          audioPlayer.dispose();
          audioHandler.dispose();
          audioSessionManager.dispose();
          lifecycleObserver.unregister();
        },
      );
      lifecycleObserver.register();

      // -- Flutter error handling ---------------------------------------------
      FlutterError.onError = (FlutterErrorDetails details) {
        FlutterError.presentError(details);
        if (kDebugMode) return;
      };

      // -- Platform dispatcher error handling (non-Flutter async errors) ------
      PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
        debugPrint('Platform error: $error\n$stack');
        return true;
      };

      // -- Launch the app inside a ProviderScope (Riverpod) -------------------
      runApp(
        ProviderScope(
          overrides: [
            preferencesServiceProvider.overrideWithValue(prefsService),
            // Override audio player and handler with pre-initialized instances
            audioPlayerProvider.overrideWithValue(audioPlayer),
            audioHandlerProvider.overrideWithValue(audioHandler),
            audioSessionManagerProvider.overrideWithValue(audioSessionManager),
            qualityPreferenceProvider.overrideWith(
              (ref) => prefsService.quality,
            ),
            themeModeProvider.overrideWith((ref) => prefsService.themeMode),
            shuffleEnabledProvider.overrideWith(
              (ref) => prefsService.shuffleEnabled,
            ),
            repeatModeProvider.overrideWith(
              (ref) => _repeatModeFromString(prefsService.repeatMode),
            ),
            forceQualityProvider.overrideWith(
              (ref) => prefsService.forceQuality,
            ),
            wifiOnlyLosslessProvider.overrideWith(
              (ref) => prefsService.wifiOnlyLossless,
            ),
            bufferDurationProvider.overrideWith(
              (ref) => prefsService.bufferDurationSeconds,
            ),
          ],
          child: const BitPerfectApp(),
        ),
      );
    },
    (Object error, StackTrace stack) {
      debugPrint('Unhandled zone error: $error\n$stack');
    },
  );
}
