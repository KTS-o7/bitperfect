import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:bitperfect/core/network/failover_client.dart';
import 'package:bitperfect/features/search/presentation/search_providers.dart';

// ---------------------------------------------------------------------------
// Cache size estimation
// ---------------------------------------------------------------------------

/// Estimated sizes of various application caches.
class CacheSizes {
  const CacheSizes({
    this.imageCacheMB = 0.0,
    this.searchCacheMB = 0.0,
  });

  /// Estimated image cache size in megabytes.
  final double imageCacheMB;

  /// Estimated search result cache size in megabytes.
  final double searchCacheMB;

  /// Total estimated cache size in megabytes.
  double get totalMB => imageCacheMB + searchCacheMB;

  /// Human-readable total size string.
  String get formattedTotal {
    if (totalMB < 1) return '${(totalMB * 1024).toStringAsFixed(0)} KB';
    return '${totalMB.toStringAsFixed(1)} MB';
  }

  /// Human-readable image cache size.
  String get formattedImageCache {
    if (imageCacheMB < 1) {
      return '${(imageCacheMB * 1024).toStringAsFixed(0)} KB';
    }
    return '${imageCacheMB.toStringAsFixed(1)} MB';
  }

  /// Human-readable search cache size.
  String get formattedSearchCache {
    if (searchCacheMB < 1) {
      return '${(searchCacheMB * 1024).toStringAsFixed(0)} KB';
    }
    return '${searchCacheMB.toStringAsFixed(1)} MB';
  }
}

// ---------------------------------------------------------------------------
// Providers
// ---------------------------------------------------------------------------

/// Provides estimated cache sizes.
///
/// These are rough estimates since exact disk usage of image caches is
/// platform-specific and not always easily queryable.
final cacheSizeProvider = Provider<CacheSizes>((ref) {
  // The cached_network_image package manages its own disk cache.
  // We provide a rough estimate; the exact size can be obtained via
  // DefaultCacheManager().store.getFileCount() but that is async and
  // platform-dependent. For the settings UI, we show a best-effort estimate.
  return const CacheSizes(
    imageCacheMB: 0.0, // Will be populated by an async init if needed.
    searchCacheMB: 0.0,
  );
});

/// Provides a snapshot of the health status for all server instances.
///
/// Returns an unmodifiable map of server URL -> [ServerHealth].
final serverHealthProvider = Provider<Map<String, ServerHealth>>((ref) {
  final client = ref.watch(failoverClientProvider);
  return client.healthMap;
});
