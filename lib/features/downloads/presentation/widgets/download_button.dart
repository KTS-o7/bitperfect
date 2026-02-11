import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:bitperfect/features/downloads/domain/download_status.dart';
import 'package:bitperfect/features/downloads/presentation/downloads_providers.dart';
import 'package:bitperfect/features/search/domain/track.dart';

/// A reusable download button widget that shows download status and handles
/// interactions for a given track.
///
/// The button displays different icons and behaviors based on the current
/// download status:
/// - `null/cancelled`: Download icon, starts download on tap
/// - `pending`: Spinning indicator with cancel option
/// - `downloading`: Progress circle with cancel option
/// - `completed`: Checkmark icon, shows delete confirmation on tap
/// - `failed`: Error icon, retries download on tap
/// - `paused`: Pause icon, resumes download on tap
class DownloadButton extends ConsumerWidget {
  const DownloadButton({
    super.key,
    required this.track,
    this.iconSize = 24,
    this.showLabel = false,
  });

  /// The track to download.
  final Track track;

  /// Size of the icon (default 24).
  final double iconSize;

  /// Whether to show a text label alongside the icon (default false).
  final bool showLabel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(trackDownloadStatusProvider(track.id));
    final progress = ref.watch(trackDownloadProgressProvider(track.id));

    final colorScheme = Theme.of(context).colorScheme;

    // Build the appropriate widget based on status
    final (icon, tooltip, semanticsLabel) = _getIconAndTooltip(
      status,
      progress,
      colorScheme,
    );

    return Semantics(
      label: semanticsLabel,
      button: true,
      child: showLabel
          ? _buildLabeledButton(context, ref, status, progress, colorScheme)
          : _buildIconButton(
              context,
              ref,
              status,
              progress,
              icon,
              tooltip,
              colorScheme,
            ),
    );
  }

  /// Returns the icon, tooltip, and semantics label for the current status.
  (Widget, String, String) _getIconAndTooltip(
    DownloadStatus? status,
    double progress,
    ColorScheme colorScheme,
  ) {
    switch (status) {
      case null:
      case DownloadStatus.cancelled:
        return (
          Icon(Icons.download_outlined, size: iconSize),
          'Download',
          'Download ${track.title}',
        );

      case DownloadStatus.pending:
        return (
          _buildPendingIcon(colorScheme),
          'Waiting',
          'Waiting to download ${track.title}',
        );

      case DownloadStatus.downloading:
        final percentage = (progress * 100).toInt();
        return (
          _buildProgressIcon(progress, colorScheme),
          '$percentage%',
          'Downloading ${track.title}, $percentage percent complete',
        );

      case DownloadStatus.completed:
        return (
          Icon(Icons.check_circle, size: iconSize, color: colorScheme.primary),
          'Downloaded',
          '${track.title} downloaded',
        );

      case DownloadStatus.failed:
        return (
          Icon(Icons.error_outline, size: iconSize, color: colorScheme.error),
          'Retry',
          'Download of ${track.title} failed, tap to retry',
        );

      case DownloadStatus.paused:
        return (
          Icon(Icons.pause_circle_outline, size: iconSize),
          'Paused',
          'Download of ${track.title} paused, tap to resume',
        );
    }
  }

  /// Builds a spinning indicator with an X overlay for pending status.
  Widget _buildPendingIcon(ColorScheme colorScheme) {
    return SizedBox(
      width: iconSize,
      height: iconSize,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox(
            width: iconSize,
            height: iconSize,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: colorScheme.primary,
            ),
          ),
          Icon(
            Icons.close,
            size: iconSize * 0.5,
            color: colorScheme.onSurfaceVariant,
          ),
        ],
      ),
    );
  }

  /// Builds a progress circle with an X overlay for downloading status.
  Widget _buildProgressIcon(double progress, ColorScheme colorScheme) {
    return SizedBox(
      width: iconSize,
      height: iconSize,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox(
            width: iconSize,
            height: iconSize,
            child: CircularProgressIndicator(
              value: progress,
              strokeWidth: 2,
              color: colorScheme.primary,
              backgroundColor: colorScheme.surfaceContainerHighest,
            ),
          ),
          Icon(
            Icons.close,
            size: iconSize * 0.5,
            color: colorScheme.onSurfaceVariant,
          ),
        ],
      ),
    );
  }

  /// Builds an icon-only button.
  Widget _buildIconButton(
    BuildContext context,
    WidgetRef ref,
    DownloadStatus? status,
    double progress,
    Widget icon,
    String tooltip,
    ColorScheme colorScheme,
  ) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: () => _handleTap(context, ref, status),
        borderRadius: BorderRadius.circular(iconSize),
        child: Padding(padding: const EdgeInsets.all(8), child: icon),
      ),
    );
  }

  /// Builds a button with icon and text label.
  Widget _buildLabeledButton(
    BuildContext context,
    WidgetRef ref,
    DownloadStatus? status,
    double progress,
    ColorScheme colorScheme,
  ) {
    final (label, icon, color) = _getLabelContent(
      status,
      progress,
      colorScheme,
    );

    return TextButton.icon(
      onPressed: () => _handleTap(context, ref, status),
      icon: icon,
      label: Text(label),
      style: TextButton.styleFrom(foregroundColor: color),
    );
  }

  /// Returns the label text, icon, and color for labeled mode.
  (String, Widget, Color?) _getLabelContent(
    DownloadStatus? status,
    double progress,
    ColorScheme colorScheme,
  ) {
    switch (status) {
      case null:
      case DownloadStatus.cancelled:
        return (
          'Download',
          Icon(Icons.download_outlined, size: iconSize),
          null,
        );

      case DownloadStatus.pending:
        return (
          'Waiting...',
          _buildPendingIcon(colorScheme),
          colorScheme.primary,
        );

      case DownloadStatus.downloading:
        final percentage = (progress * 100).toInt();
        return (
          '$percentage%',
          _buildProgressIcon(progress, colorScheme),
          colorScheme.primary,
        );

      case DownloadStatus.completed:
        return (
          'Downloaded',
          Icon(Icons.check_circle, size: iconSize, color: colorScheme.primary),
          colorScheme.primary,
        );

      case DownloadStatus.failed:
        return (
          'Retry',
          Icon(Icons.error_outline, size: iconSize, color: colorScheme.error),
          colorScheme.error,
        );

      case DownloadStatus.paused:
        return (
          'Resume',
          Icon(Icons.pause_circle_outline, size: iconSize),
          null,
        );
    }
  }

  /// Handles tap based on the current download status.
  Future<void> _handleTap(
    BuildContext context,
    WidgetRef ref,
    DownloadStatus? status,
  ) async {
    HapticFeedback.lightImpact();

    switch (status) {
      case null:
      case DownloadStatus.cancelled:
        await _startDownload(context, ref);

      case DownloadStatus.pending:
      case DownloadStatus.downloading:
        await _cancelDownload(context, ref);

      case DownloadStatus.completed:
        await _confirmAndDelete(context, ref);

      case DownloadStatus.failed:
      case DownloadStatus.paused:
        await _retryDownload(context, ref);
    }
  }

  /// Starts a new download.
  Future<void> _startDownload(BuildContext context, WidgetRef ref) async {
    final notifier = ref.read(downloadsProvider.notifier);
    final success = await notifier.download(track);

    if (!context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          success ? 'Downloading "${track.title}"' : 'Failed to start download',
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  /// Cancels an active download.
  Future<void> _cancelDownload(BuildContext context, WidgetRef ref) async {
    final notifier = ref.read(downloadsProvider.notifier);
    await notifier.cancel(track.id);

    if (!context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Download cancelled for "${track.title}"'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  /// Shows confirmation dialog and deletes the download if confirmed.
  Future<void> _confirmAndDelete(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Download'),
        content: Text('Remove "${track.title}" from downloads?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;

    final notifier = ref.read(downloadsProvider.notifier);
    await notifier.delete(track.id);

    if (!context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('"${track.title}" removed from downloads'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  /// Retries a failed or paused download.
  Future<void> _retryDownload(BuildContext context, WidgetRef ref) async {
    final notifier = ref.read(downloadsProvider.notifier);
    await notifier.retry(track.id);

    if (!context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Retrying download for "${track.title}"'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
