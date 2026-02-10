import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Sleep timer modes.
enum SleepTimerMode {
  off,
  minutes15,
  minutes30,
  minutes45,
  minutes60,
  endOfTrack,
}

/// State of the sleep timer.
///
/// Uses [endTime] instead of [remaining] to avoid per-second state updates.
/// The remaining time is computed on-demand via [remaining] getter.
class SleepTimerState {
  const SleepTimerState({this.mode = SleepTimerMode.off, this.endTime});

  final SleepTimerMode mode;

  /// When the timer should fire. Null if timer is off or mode is endOfTrack.
  final DateTime? endTime;

  bool get isActive => mode != SleepTimerMode.off;

  /// Computes remaining time on-demand (no state updates needed).
  Duration get remaining {
    if (endTime == null) return Duration.zero;
    final diff = endTime!.difference(DateTime.now());
    return diff.isNegative ? Duration.zero : diff;
  }

  SleepTimerState copyWith({SleepTimerMode? mode, DateTime? endTime}) {
    return SleepTimerState(mode: mode ?? this.mode, endTime: endTime);
  }
}

/// Manages the sleep timer.
///
/// Battery-optimized: uses a single delayed timer instead of periodic updates.
/// UI components should use their own local timers for display updates.
class SleepTimerNotifier extends StateNotifier<SleepTimerState> {
  SleepTimerNotifier() : super(const SleepTimerState());

  Timer? _endTimer;

  /// Callback invoked when the timer fires (should pause playback).
  void Function()? onTimerFired;

  void setMode(SleepTimerMode mode) {
    _endTimer?.cancel();
    _endTimer = null;

    if (mode == SleepTimerMode.off) {
      state = const SleepTimerState();
      return;
    }

    if (mode == SleepTimerMode.endOfTrack) {
      state = SleepTimerState(mode: mode);
      // The "end of track" mode is checked by PlayerNotifier, not by a timer.
      return;
    }

    final duration = switch (mode) {
      SleepTimerMode.minutes15 => const Duration(minutes: 15),
      SleepTimerMode.minutes30 => const Duration(minutes: 30),
      SleepTimerMode.minutes45 => const Duration(minutes: 45),
      SleepTimerMode.minutes60 => const Duration(minutes: 60),
      _ => Duration.zero,
    };

    final endTime = DateTime.now().add(duration);
    state = SleepTimerState(mode: mode, endTime: endTime);

    // Single timer that fires when sleep should occur - no per-second updates!
    _endTimer = Timer(duration, () {
      onTimerFired?.call();
      _endTimer = null;
      state = const SleepTimerState();
    });
  }

  /// Called when a track ends. If mode is endOfTrack, fire the timer.
  void onTrackEnded() {
    if (state.mode == SleepTimerMode.endOfTrack) {
      onTimerFired?.call();
      state = const SleepTimerState();
    }
  }

  /// Extends the timer by adding more time (useful for "add 5 minutes" feature).
  void extendTimer(Duration additionalTime) {
    if (state.endTime == null || !state.isActive) return;

    _endTimer?.cancel();

    final newEndTime = state.endTime!.add(additionalTime);
    final remaining = newEndTime.difference(DateTime.now());

    if (remaining <= Duration.zero) {
      // Timer would have already fired
      onTimerFired?.call();
      state = const SleepTimerState();
      return;
    }

    state = state.copyWith(endTime: newEndTime);
    _endTimer = Timer(remaining, () {
      onTimerFired?.call();
      _endTimer = null;
      state = const SleepTimerState();
    });
  }

  @override
  void dispose() {
    _endTimer?.cancel();
    super.dispose();
  }
}

/// The sleep timer provider.
final sleepTimerProvider =
    StateNotifierProvider<SleepTimerNotifier, SleepTimerState>((ref) {
      return SleepTimerNotifier();
    });
