import 'dart:async';
import 'dart:ui';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:bitperfect/core/utils/image_url_builder.dart';
import 'package:bitperfect/features/lyrics/domain/synced_lyrics.dart';
import 'package:bitperfect/features/lyrics/presentation/lyrics_providers.dart';
import 'package:bitperfect/features/player/presentation/audio_player_provider.dart';
import 'package:bitperfect/features/search/domain/track.dart';

/// Full-screen lyrics page with blurred artwork background and synced
/// line-by-line scrolling.
class LyricsPage extends ConsumerStatefulWidget {
  const LyricsPage({super.key});

  @override
  ConsumerState<LyricsPage> createState() => _LyricsPageState();
}

class _LyricsPageState extends ConsumerState<LyricsPage> {
  final ScrollController _scrollController = ScrollController();

  /// Index of the last line we scrolled to, to avoid redundant animations.
  int _lastScrolledToIndex = -1;

  /// Whether the user is currently interacting with the scroll view.
  bool _userIsScrolling = false;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final track = ref.watch(playerStateProvider.select((s) => s.currentTrack));
    final position = ref.watch(playerStateProvider.select((s) => s.position));
    final lyricsAsync = ref.watch(currentLyricsProvider);

    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.keyboard_arrow_down, size: 32),
          color: Colors.white,
          onPressed: () => context.pop(),
        ),
        actions: const [],
      ),
      body: Builder(
        builder: (context) {
          final coverArtId = track?.coverArtId;
          return Stack(
            fit: StackFit.expand,
            children: [
              // -- Blurred artwork background ------------------------------------
              if (coverArtId != null)
                _BlurredBackground(coverArtId: coverArtId),

              // Dark overlay for readability.
              Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.6),
                      Colors.black.withValues(alpha: 0.85),
                      Colors.black.withValues(alpha: 0.95),
                    ],
                  ),
                ),
              ),

              // -- Content -------------------------------------------------------
              SafeArea(
                child: Column(
                  children: [
                    // Track info header.
                    if (track != null) _TrackHeader(track: track),

                    // Lyrics body.
                    Expanded(
                      child: lyricsAsync.when(
                        loading: () => const Center(
                          child: CircularProgressIndicator(
                            color: Colors.white54,
                            strokeWidth: 2,
                          ),
                        ),
                        error: (error, _) => Center(
                          child: Padding(
                            padding: const EdgeInsets.all(32),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.music_off_outlined,
                                  color: Colors.white38,
                                  size: 48,
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  'Unable to load lyrics',
                                  style: Theme.of(context).textTheme.titleMedium
                                      ?.copyWith(color: Colors.white70),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Please try again later.',
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(color: Colors.white38),
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 24),
                                OutlinedButton.icon(
                                  onPressed: () {
                                    ref.invalidate(currentLyricsProvider);
                                  },
                                  icon: const Icon(Icons.refresh, size: 18),
                                  label: const Text('Retry'),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: Colors.white70,
                                    side: const BorderSide(
                                      color: Colors.white38,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        data: (lyrics) {
                          if (lyrics == null || lyrics.lines.isEmpty) {
                            return Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.music_note_outlined,
                                    color: Colors.white24,
                                    size: 64,
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    'No lyrics available',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium
                                        ?.copyWith(color: Colors.white38),
                                  ),
                                ],
                              ),
                            );
                          }

                          if (lyrics.isTimeSynced) {
                            return _SyncedLyricsView(
                              lyrics: lyrics,
                              position: position,
                              scrollController: _scrollController,
                              lastScrolledToIndex: _lastScrolledToIndex,
                              userIsScrolling: _userIsScrolling,
                              onScrolledToIndex: (index) {
                                _lastScrolledToIndex = index;
                              },
                              onUserScrollStateChanged: (isScrolling) {
                                _userIsScrolling = isScrolling;
                              },
                            );
                          } else {
                            return _StaticLyricsView(lyrics: lyrics);
                          }
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

// =============================================================================
// Blurred background
// =============================================================================

class _BlurredBackground extends StatelessWidget {
  const _BlurredBackground({required this.coverArtId});

  final String coverArtId;

  /// The blurred background doesn't need full resolution; keep memory usage low.
  static const int _blurredCacheSize = 200;

  @override
  Widget build(BuildContext context) {
    final url = buildCoverArtUrl(coverArtId, size: 640);
    if (url == null) return const SizedBox.expand();

    return CachedNetworkImage(
      imageUrl: url,
      fit: BoxFit.cover,
      memCacheWidth: _blurredCacheSize,
      memCacheHeight: _blurredCacheSize,
      imageBuilder: (context, imageProvider) {
        return Container(
          decoration: BoxDecoration(
            image: DecorationImage(image: imageProvider, fit: BoxFit.cover),
          ),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 40, sigmaY: 40),
            child: Container(color: Colors.black.withValues(alpha: 0.3)),
          ),
        );
      },
      errorWidget: (_, url, error) => const SizedBox.expand(),
      placeholder: (_, url) => const SizedBox.expand(),
    );
  }
}

// =============================================================================
// Track header
// =============================================================================

class _TrackHeader extends StatelessWidget {
  const _TrackHeader({required this.track});

  final Track track;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      child: Column(
        children: [
          Text(
            track.title,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Text(
            track.primaryArtist,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: Colors.white60),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// Synced lyrics view
// =============================================================================

class _SyncedLyricsView extends StatefulWidget {
  const _SyncedLyricsView({
    required this.lyrics,
    required this.position,
    required this.scrollController,
    required this.lastScrolledToIndex,
    required this.userIsScrolling,
    required this.onScrolledToIndex,
    required this.onUserScrollStateChanged,
  });

  final SyncedLyrics lyrics;
  final Duration position;
  final ScrollController scrollController;
  final int lastScrolledToIndex;
  final bool userIsScrolling;
  final ValueChanged<int> onScrolledToIndex;
  final ValueChanged<bool> onUserScrollStateChanged;

  @override
  State<_SyncedLyricsView> createState() => _SyncedLyricsViewState();
}

class _SyncedLyricsViewState extends State<_SyncedLyricsView> {
  static const double _lineHeight = 56.0;
  static const double _topPadding = 120.0;

  /// Timer for resetting user scroll state after manual interaction.
  Timer? _scrollResetTimer;

  @override
  void dispose() {
    _scrollResetTimer?.cancel();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant _SyncedLyricsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    _autoScrollIfNeeded();
  }

  /// Schedules an auto-scroll animation when the active lyric line changes.
  void _autoScrollIfNeeded() {
    final currentIndex = widget.lyrics.getLineIndexAt(widget.position);

    if (currentIndex != null &&
        currentIndex != widget.lastScrolledToIndex &&
        !widget.userIsScrolling &&
        widget.scrollController.hasClients) {
      final targetOffset = (currentIndex * _lineHeight) - _topPadding;
      final clampedOffset = targetOffset.clamp(
        0.0,
        widget.scrollController.position.maxScrollExtent,
      );

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (widget.scrollController.hasClients) {
          widget.scrollController.animateTo(
            clampedOffset,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOutCubic,
          );
          widget.onScrolledToIndex(currentIndex);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentIndex = widget.lyrics.getLineIndexAt(widget.position);

    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification is ScrollStartNotification &&
            notification.dragDetails != null) {
          widget.onUserScrollStateChanged(true);
        } else if (notification is ScrollEndNotification) {
          // Resume auto-scroll after a short delay.
          _scrollResetTimer?.cancel();
          _scrollResetTimer = Timer(const Duration(seconds: 3), () {
            if (mounted) {
              widget.onUserScrollStateChanged(false);
            }
          });
        }
        return false;
      },
      child: ListView.builder(
        controller: widget.scrollController,
        padding: EdgeInsets.only(
          top: _topPadding,
          bottom: MediaQuery.of(context).size.height * 0.5,
          left: 24,
          right: 24,
        ),
        itemCount: widget.lyrics.lines.length,
        itemExtent: _lineHeight,
        itemBuilder: (context, index) {
          final line = widget.lyrics.lines[index];
          final isCurrent = index == currentIndex;
          final isPast = currentIndex != null && index < currentIndex;

          return GestureDetector(
            onTap: () {
              // Seek to this line's start time.
              _seekToLine(context, line.startTime);
            },
            child: AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 200),
              style: TextStyle(
                fontFamily: 'sans-serif',
                fontSize: isCurrent ? 22 : 16,
                fontWeight: isCurrent ? FontWeight.bold : FontWeight.w400,
                color: isCurrent
                    ? Colors.white
                    : isPast
                    ? Colors.white24
                    : Colors.white54,
                height: 1.4,
              ),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  line.text,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  void _seekToLine(BuildContext context, Duration position) {
    // Access the audio player seek function through a ProviderScope lookup.
    // This is a common pattern for accessing providers from non-Consumer
    // widgets. The actual seek implementation lives in the PlayerNotifier.
    try {
      final container = ProviderScope.containerOf(context);
      container.read(playerStateProvider.notifier).seek(position);
    } catch (e) {
      // Provider lookup failed - this can happen during widget disposal.
      debugPrint('[BitPerfect] Lyrics seek failed: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to seek to this line'),
            behavior: SnackBarBehavior.floating,
            duration: Duration(seconds: 2),
          ),
        );
      }
    }
  }
}

// =============================================================================
// Static (unsynced) lyrics view
// =============================================================================

class _StaticLyricsView extends StatelessWidget {
  const _StaticLyricsView({required this.lyrics});

  final SyncedLyrics lyrics;

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      itemCount: lyrics.lines.length,
      itemBuilder: (context, index) {
        final line = lyrics.lines[index];
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Text(
            line.text,
            style: Theme.of(
              context,
            ).textTheme.bodyLarge?.copyWith(color: Colors.white70, height: 1.6),
          ),
        );
      },
    );
  }
}
