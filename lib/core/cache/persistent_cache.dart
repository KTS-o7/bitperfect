import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';

// ---------------------------------------------------------------------------
// Cache entry wrapper
// ---------------------------------------------------------------------------

/// Wraps a cached value with metadata (creation timestamp) for TTL checks.
///
/// Stored as a JSON string inside Hive so we avoid needing a Hive TypeAdapter.
class CacheEntry {
  CacheEntry({required this.data, DateTime? createdAt})
    : createdAt = createdAt ?? DateTime.now();

  /// The cached payload serialised as a JSON-encodable value (usually a Map).
  final dynamic data;

  /// When this entry was written to the cache.
  final DateTime createdAt;

  /// Serialise to a JSON string for Hive storage.
  String toJsonString() {
    return jsonEncode({
      'data': data,
      'createdAt': createdAt.millisecondsSinceEpoch,
    });
  }

  /// Deserialise from the JSON string stored in Hive.
  factory CacheEntry.fromJsonString(String jsonString) {
    final map = jsonDecode(jsonString) as Map<String, dynamic>;
    return CacheEntry(
      data: map['data'],
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['createdAt'] as int),
    );
  }
}

// ---------------------------------------------------------------------------
// Persistent cache
// ---------------------------------------------------------------------------

/// A Hive-backed disk cache with automatic TTL expiration.
///
/// Values are stored as JSON strings via [CacheEntry] so no custom Hive
/// adapters are required.
///
/// ```dart
/// final cache = PersistentCache(boxName: 'search_results');
/// await cache.init();
/// await cache.put('query:flutter', searchResultJson);
/// final data = await cache.get('query:flutter');
/// ```
class PersistentCache {
  /// Creates a persistent cache backed by a Hive box named [boxName].
  ///
  /// [ttl] controls how long entries are considered valid (default: 24 hours).
  PersistentCache({
    required this.boxName,
    this.ttl = const Duration(hours: 24),
  });

  /// Name of the underlying Hive box.
  final String boxName;

  /// Time-to-live for cache entries.
  final Duration ttl;

  /// The opened Hive box (stores JSON strings).
  late Box<String> _box;

  /// Whether [init] has been called.
  bool _isInitialised = false;

  // -------------------------------------------------------------------------
  // Lifecycle
  // -------------------------------------------------------------------------

  /// Open the Hive box. Must be called once before any read/write operations.
  Future<void> init() async {
    if (_isInitialised) return;
    _box = await Hive.openBox<String>(boxName);
    _isInitialised = true;
  }

  /// Ensure the box is open; throws if [init] has not been called.
  void _ensureInitialised() {
    if (!_isInitialised) {
      throw StateError(
        'PersistentCache "$boxName" has not been initialised. '
        'Call init() before performing cache operations.',
      );
    }
  }

  // -------------------------------------------------------------------------
  // Core operations
  // -------------------------------------------------------------------------

  /// Retrieves the cached value for [key], or `null` if the key is missing or
  /// the entry has expired.
  ///
  /// Expired entries are lazily removed on access.
  Future<dynamic> get(String key) async {
    _ensureInitialised();

    final raw = _box.get(key);
    if (raw == null) return null;

    try {
      final entry = CacheEntry.fromJsonString(raw);

      if (_isEntryExpired(entry)) {
        await _box.delete(key);
        return null;
      }

      return entry.data;
    } catch (e) {
      // Corrupt entry — remove it.
      debugPrint('[BitPerfect] Removing corrupt cache entry for key=$key: $e');
      await _box.delete(key);
      return null;
    }
  }

  /// Stores [value] under [key]. [value] must be JSON-encodable.
  Future<void> put(String key, dynamic value) async {
    _ensureInitialised();

    final entry = CacheEntry(data: value);
    await _box.put(key, entry.toJsonString());
  }

  /// Removes the entry for [key].
  Future<void> remove(String key) async {
    _ensureInitialised();
    await _box.delete(key);
  }

  /// Removes **all** entries from the cache.
  Future<void> clear() async {
    _ensureInitialised();
    await _box.clear();
  }

  /// Returns `true` if [key] exists **and** its TTL has expired.
  ///
  /// Returns `false` if the key does not exist or the entry is still fresh.
  bool isExpired(String key) {
    _ensureInitialised();

    final raw = _box.get(key);
    if (raw == null) return false;

    try {
      final entry = CacheEntry.fromJsonString(raw);
      return _isEntryExpired(entry);
    } catch (e) {
      debugPrint('[BitPerfect] Corrupt cache entry detected for key=$key: $e');
      return true; // Corrupt → treat as expired.
    }
  }

  /// Whether [key] exists in the cache (regardless of expiration).
  bool containsKey(String key) {
    _ensureInitialised();
    return _box.containsKey(key);
  }

  /// Number of entries currently stored.
  int get length {
    _ensureInitialised();
    return _box.length;
  }

  /// Removes all expired entries from the cache.
  ///
  /// Useful as a periodic maintenance task.
  Future<int> pruneExpired() async {
    _ensureInitialised();

    final keysToRemove = <dynamic>[];
    for (final key in _box.keys) {
      final raw = _box.get(key);
      if (raw == null) continue;
      try {
        final entry = CacheEntry.fromJsonString(raw);
        if (_isEntryExpired(entry)) {
          keysToRemove.add(key);
        }
      } catch (e) {
        debugPrint(
          '[BitPerfect] Marking corrupt cache entry for removal: $key',
        );
        keysToRemove.add(key);
      }
    }

    await _box.deleteAll(keysToRemove);
    return keysToRemove.length;
  }

  /// Close the underlying Hive box.
  Future<void> dispose() async {
    if (_isInitialised) {
      await _box.close();
      _isInitialised = false;
    }
  }

  // -------------------------------------------------------------------------
  // Helpers
  // -------------------------------------------------------------------------

  bool _isEntryExpired(CacheEntry entry) {
    return DateTime.now().difference(entry.createdAt) > ttl;
  }
}
