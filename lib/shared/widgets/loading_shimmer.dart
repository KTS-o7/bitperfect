import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

/// A shimmer loading placeholder that mimics a list tile layout.
///
/// Used as a skeleton screen while search results are loading.
class LoadingShimmer extends StatelessWidget {
  const LoadingShimmer({
    super.key,
    this.itemCount = 8,
    this.leadingSize = 48,
    this.leadingBorderRadius = 6,
    this.isCircularLeading = false,
  });

  /// Number of shimmer list-tile placeholders to show.
  final int itemCount;

  /// Size of the leading square/circle placeholder.
  final double leadingSize;

  /// Border radius of the leading placeholder (ignored if circular).
  final double leadingBorderRadius;

  /// Whether the leading placeholder should be circular (for artist tiles).
  final bool isCircularLeading;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final baseColor = colorScheme.surfaceContainerHigh;
    final highlightColor = colorScheme.surfaceContainerHighest;

    return Shimmer.fromColors(
      baseColor: baseColor,
      highlightColor: highlightColor,
      child: ListView.builder(
        physics: const NeverScrollableScrollPhysics(),
        itemCount: itemCount,
        padding: const EdgeInsets.symmetric(vertical: 8),
        itemBuilder: (context, index) => _ShimmerTile(
          leadingSize: leadingSize,
          leadingBorderRadius: leadingBorderRadius,
          isCircular: isCircularLeading,
        ),
      ),
    );
  }
}

class _ShimmerTile extends StatelessWidget {
  const _ShimmerTile({
    required this.leadingSize,
    required this.leadingBorderRadius,
    required this.isCircular,
  });

  final double leadingSize;
  final double leadingBorderRadius;
  final bool isCircular;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          // Leading placeholder
          Container(
            width: leadingSize,
            height: leadingSize,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: isCircular
                  ? null
                  : BorderRadius.circular(leadingBorderRadius),
              shape: isCircular ? BoxShape.circle : BoxShape.rectangle,
            ),
          ),
          const SizedBox(width: 12),
          // Title + subtitle lines
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  height: 14,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  height: 12,
                  width: 160,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
