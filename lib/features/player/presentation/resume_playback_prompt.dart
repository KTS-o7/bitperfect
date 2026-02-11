import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:bitperfect/core/constants/app_defaults.dart';
import 'package:bitperfect/features/player/presentation/audio_player_provider.dart';
import 'package:bitperfect/features/search/domain/track.dart';
import 'package:bitperfect/main.dart';

/// Provides the resume state data from preferences.
///
/// Returns null if there's no saved playback state to resume.
final resumeStateProvider = FutureProvider<ResumeState?>((ref) async {
  final prefs = ref.watch(preferencesServiceProvider);

  final trackId = prefs.lastTrackId;
  final positionMs = prefs.lastPositionMs;
  final queueJson = prefs.lastQueue;

  if (trackId == null || queueJson == null) return null;

  try {
    final queueData = jsonDecode(queueJson) as List<dynamic>;
    if (queueData.isEmpty) return null;

    final tracks = queueData
        .map((json) => Track.fromJson(json as Map<String, dynamic>))
        .toList();

    // Find the track in the queue
    final trackIndex = tracks.indexWhere((t) => t.id == trackId);
    if (trackIndex < 0) return null;

    final track = tracks[trackIndex];

    return ResumeState(
      track: track,
      positionMs: positionMs,
      tracks: tracks,
      trackIndex: trackIndex,
    );
  } catch (e) {
    debugPrint('[BitPerfect] Failed to parse resume state: $e');
    return null;
  }
});

/// Data class for saved playback state.
class ResumeState {
  const ResumeState({
    required this.track,
    required this.positionMs,
    required this.tracks,
    required this.trackIndex,
  });

  final Track track;
  final int positionMs;
  final List<Track> tracks;
  final int trackIndex;

  String get formattedPosition {
    final duration = Duration(milliseconds: positionMs);
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }
}

/// A banner that prompts the user to resume playback from their last session.
///
/// Shows at the top of the screen when there's saved playback state.
/// Automatically dismisses after 10 seconds or when the user interacts.
class ResumePlaybackPrompt extends ConsumerStatefulWidget {
  const ResumePlaybackPrompt({super.key});

  @override
  ConsumerState<ResumePlaybackPrompt> createState() =>
      _ResumePlaybackPromptState();
}

class _ResumePlaybackPromptState extends ConsumerState<ResumePlaybackPrompt>
    with SingleTickerProviderStateMixin {
  bool _dismissed = false;
  bool _resuming = false;
  late AnimationController _animationController;
  late Animation<Offset> _slideAnimation;

  /// Timer for auto-dismissing the prompt.
  Timer? _autoDismissTimer;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _slideAnimation =
        Tween<Offset>(begin: const Offset(0, -1), end: Offset.zero).animate(
          CurvedAnimation(
            parent: _animationController,
            curve: Curves.easeOutCubic,
          ),
        );

    // Auto-dismiss after configured duration
    _autoDismissTimer = Timer(
      Duration(seconds: AppDefaults.resumePromptAutoDismissSeconds),
      () {
        if (mounted && !_dismissed && !_resuming) {
          _dismiss();
        }
      },
    );
  }

  @override
  void dispose() {
    _autoDismissTimer?.cancel();
    _animationController.dispose();
    super.dispose();
  }

  void _dismiss() {
    if (_dismissed) return;
    setState(() => _dismissed = true);
    _animationController.reverse();
  }

  Future<void> _resume(ResumeState resumeState) async {
    if (_resuming) return;
    setState(() => _resuming = true);

    final queueNotifier = ref.read(queueProvider.notifier);
    final playerNotifier = ref.read(playerStateProvider.notifier);

    // Load the queue
    queueNotifier.playAll(resumeState.tracks);
    queueNotifier.setCurrentIndex(resumeState.trackIndex);

    // Play from the queue
    final queueItems = ref.read(queueProvider);
    if (resumeState.trackIndex < queueItems.length) {
      await playerNotifier.playFromQueue(
        queueItems[resumeState.trackIndex].queueId,
      );

      // Seek to saved position (with small delay to ensure playback started)
      await Future.delayed(const Duration(milliseconds: 500));
      await playerNotifier.seek(Duration(milliseconds: resumeState.positionMs));
    }

    // Clear the saved state so we don't prompt again
    await ref.read(preferencesServiceProvider).clearResumeState();

    _dismiss();
  }

  @override
  Widget build(BuildContext context) {
    final resumeStateAsync = ref.watch(resumeStateProvider);

    return resumeStateAsync.when(
      loading: () => const SizedBox.shrink(),
      error: (_, _) => const SizedBox.shrink(),
      data: (resumeState) {
        if (resumeState == null || _dismissed) {
          return const SizedBox.shrink();
        }

        // Trigger entrance animation
        if (!_animationController.isAnimating &&
            _animationController.value == 0) {
          _animationController.forward();
        }

        return SlideTransition(
          position: _slideAnimation,
          child: _ResumePromptCard(
            resumeState: resumeState,
            isResuming: _resuming,
            onResume: () => _resume(resumeState),
            onDismiss: _dismiss,
          ),
        );
      },
    );
  }
}

class _ResumePromptCard extends StatelessWidget {
  const _ResumePromptCard({
    required this.resumeState,
    required this.isResuming,
    required this.onResume,
    required this.onDismiss,
  });

  final ResumeState resumeState;
  final bool isResuming;
  final VoidCallback onResume;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return SafeArea(
      bottom: false,
      child: Container(
        margin: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: colorScheme.primaryContainer,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.2),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: isResuming ? null : onResume,
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  // Play icon
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: colorScheme.primary,
                      shape: BoxShape.circle,
                    ),
                    child: isResuming
                        ? Padding(
                            padding: const EdgeInsets.all(12),
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: colorScheme.onPrimary,
                            ),
                          )
                        : Icon(
                            Icons.play_arrow_rounded,
                            color: colorScheme.onPrimary,
                            size: 28,
                          ),
                  ),
                  const SizedBox(width: 12),

                  // Track info
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Resume playback',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: colorScheme.onPrimaryContainer.withValues(
                              alpha: 0.7,
                            ),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          resumeState.track.title,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: colorScheme.onPrimaryContainer,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          '${resumeState.track.primaryArtist} • ${resumeState.formattedPosition}',
                          style: TextStyle(
                            fontSize: 12,
                            color: colorScheme.onPrimaryContainer.withValues(
                              alpha: 0.7,
                            ),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),

                  // Dismiss button
                  IconButton(
                    onPressed: onDismiss,
                    icon: Icon(
                      Icons.close_rounded,
                      color: colorScheme.onPrimaryContainer.withValues(
                        alpha: 0.7,
                      ),
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
