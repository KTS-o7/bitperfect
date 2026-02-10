import 'package:flutter/material.dart';

/// A centered error-state widget used throughout BitPerfect for failed loads.
///
/// Displays an [icon] (defaults to a warning icon), a [message] describing what
/// went wrong, and an optional retry button. The layout is vertically centered
/// so it works as the sole child of a page body, inside a [SliverFillRemaining],
/// or anywhere a flexible error placeholder is needed.
///
/// ```dart
/// ErrorDisplay(
///   message: 'Could not load albums.',
///   onRetry: () => ref.invalidate(albumsProvider),
/// )
/// ```
class ErrorDisplay extends StatelessWidget {
  const ErrorDisplay({
    super.key,
    required this.message,
    this.onRetry,
    this.icon,
  });

  /// Human-readable error message displayed below the icon.
  final String message;

  /// When provided, a "Retry" button is rendered beneath the message.
  final VoidCallback? onRetry;

  /// Icon shown above the message. Defaults to [Icons.error_outline_rounded].
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Icon
            Icon(
              icon ?? Icons.error_outline_rounded,
              size: 56,
              color: colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 16),

            // Message
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),

            // Retry button
            if (onRetry != null) ...[
              const SizedBox(height: 24),
              FilledButton.tonal(
                onPressed: onRetry,
                style: FilledButton.styleFrom(
                  backgroundColor: colorScheme.secondaryContainer,
                  foregroundColor: colorScheme.onSecondaryContainer,
                ),
                child: const Text('Retry'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
