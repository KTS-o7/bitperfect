import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import 'package:bitperfect/core/network/failover_client.dart';
import 'package:bitperfect/features/search/presentation/search_providers.dart';

// ---------------------------------------------------------------------------
// Cache size estimation
// ---------------------------------------------------------------------------

/// Measured sizes of various application caches.
class CacheSizes {
  const CacheSizes({
    this.imageCacheMB = 0.0,
    this.searchCacheMB = 0.0,
    this.tempCacheMB = 0.0,
  });

  /// Estimated image cache size in megabytes.
  final double imageCacheMB;

  /// Estimated search result cache size in megabytes.
  final double searchCacheMB;

  /// Temp/cache directory size in megabytes (includes audio buffers).
  final double tempCacheMB;

  /// Total estimated cache size in megabytes.
  double get totalMB => imageCacheMB + searchCacheMB + tempCacheMB;

  /// Human-readable total size string.
  String get formattedTotal => _formatMB(totalMB);

  /// Human-readable image cache size.
  String get formattedImageCache => _formatMB(imageCacheMB);

  /// Human-readable search cache size.
  String get formattedSearchCache => _formatMB(searchCacheMB);

  /// Human-readable temp cache size.
  String get formattedTempCache => _formatMB(tempCacheMB);

  String _formatMB(double mb) {
    if (mb < 1) return '${(mb * 1024).toStringAsFixed(0)} KB';
    if (mb >= 1024) return '${(mb / 1024).toStringAsFixed(2)} GB';
    return '${mb.toStringAsFixed(1)} MB';
  }
}

// ---------------------------------------------------------------------------
// Providers
// ---------------------------------------------------------------------------

/// Provides measured cache sizes (async).
final cacheSizeProvider = FutureProvider<CacheSizes>((ref) async {
  double tempCacheMB = 0.0;

  try {
    final cacheDir = await getTemporaryDirectory();
    if (cacheDir.existsSync()) {
      tempCacheMB = await _getDirectorySizeMB(cacheDir);
    }
  } catch (e) {
    debugPrint('[BitPerfect] Failed to get cache directory size: $e');
  }

  return CacheSizes(
    imageCacheMB: 0.0, // Included in tempCacheMB
    searchCacheMB: 0.0,
    tempCacheMB: tempCacheMB,
  );
});

/// Calculate total size of a directory in MB.
Future<double> _getDirectorySizeMB(Directory dir) async {
  int totalBytes = 0;
  try {
    await for (final entity in dir.list(recursive: true, followLinks: false)) {
      if (entity is File) {
        try {
          totalBytes += await entity.length();
        } catch (e) {
          // Skip files we can't read (permissions, in-use, etc.)
          debugPrint('[BitPerfect] Skipped file during size calculation: $e');
        }
      }
    }
  } catch (e) {
    debugPrint('[BitPerfect] Failed to iterate cache directory: $e');
  }
  return totalBytes / (1024 * 1024);
}

/// Provides a snapshot of the health status for all server instances.
///
/// Returns an unmodifiable map of server URL -> [ServerHealth].
final serverHealthProvider = Provider<Map<String, ServerHealth>>((ref) {
  final client = ref.watch(failoverClientProvider);
  return client.healthMap;
});
