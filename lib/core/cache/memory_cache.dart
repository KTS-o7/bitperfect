import 'dart:collection';

/// A generic LRU (Least Recently Used) in-memory cache.
///
/// When the cache reaches [maxSize], the least-recently-accessed entry is
/// evicted to make room for new insertions.
///
/// ```dart
/// final cache = MemoryCache<String>(maxSize: 100);
/// cache.put('key', 'value');
/// print(cache.get('key')); // 'value'
/// ```
class MemoryCache<T> {
  /// Creates an LRU cache with the given [maxSize].
  ///
  /// [maxSize] defaults to 200 items.
  MemoryCache({this.maxSize = 200}) : assert(maxSize > 0);

  /// Maximum number of entries the cache will hold before evicting.
  final int maxSize;

  /// Internal ordered map. The *most recently used* entry is at the **end**;
  /// the *least recently used* entry is at the **beginning**.
  final LinkedHashMap<String, T> _store = LinkedHashMap<String, T>();

  // -------------------------------------------------------------------------
  // Stats
  // -------------------------------------------------------------------------

  int _hitCount = 0;
  int _missCount = 0;

  /// Number of cache hits since creation (or last [resetStats]).
  int get hitCount => _hitCount;

  /// Number of cache misses since creation (or last [resetStats]).
  int get missCount => _missCount;

  /// Total number of lookups ([hitCount] + [missCount]).
  int get totalLookups => _hitCount + _missCount;

  /// Hit rate as a ratio (0.0 .. 1.0). Returns 0 if no lookups have occurred.
  double get hitRate => totalLookups == 0 ? 0 : _hitCount / totalLookups;

  /// Reset [hitCount] and [missCount] to zero.
  void resetStats() {
    _hitCount = 0;
    _missCount = 0;
  }

  // -------------------------------------------------------------------------
  // Core operations
  // -------------------------------------------------------------------------

  /// Retrieves the value associated with [key], or `null` if it is not present.
  ///
  /// Accessing an entry promotes it to *most recently used*.
  T? get(String key) {
    final value = _store.remove(key);
    if (value != null) {
      // Re-insert so it moves to the end (most-recently used).
      _store[key] = value;
      _hitCount++;
      return value;
    }
    _missCount++;
    return null;
  }

  /// Inserts or updates the entry for [key].
  ///
  /// If the cache is already at [maxSize] and [key] is not present, the
  /// least-recently-used entry is evicted first.
  void put(String key, T value) {
    // If the key already exists, remove it first so re-insertion places it at
    // the end.
    if (_store.containsKey(key)) {
      _store.remove(key);
    } else if (_store.length >= maxSize) {
      // Evict the oldest (first) entry.
      _store.remove(_store.keys.first);
    }
    _store[key] = value;
  }

  /// Removes the entry for [key] and returns the value, or `null` if absent.
  T? remove(String key) {
    return _store.remove(key);
  }

  /// Removes all entries from the cache.
  void clear() {
    _store.clear();
  }

  /// Whether the cache contains an entry for [key].
  ///
  /// Note: this does **not** promote the entry or affect stats.
  bool containsKey(String key) {
    return _store.containsKey(key);
  }

  /// The current number of entries in the cache.
  int get length => _store.length;

  /// Whether the cache has no entries.
  bool get isEmpty => _store.isEmpty;

  /// Whether the cache has at least one entry.
  bool get isNotEmpty => _store.isNotEmpty;

  /// Returns all keys currently in the cache (unordered snapshot).
  Iterable<String> get keys => _store.keys;

  @override
  String toString() =>
      'MemoryCache<$T>(size: ${_store.length}/$maxSize, '
      'hits: $_hitCount, misses: $_missCount, '
      'hitRate: ${(hitRate * 100).toStringAsFixed(1)}%)';
}
