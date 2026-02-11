import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bitperfect/core/constants/quality_tiers.dart';

/// Thin wrapper around [SharedPreferences] for persisting user settings.
class PreferencesService {
  PreferencesService(this._prefs);

  final SharedPreferences _prefs;

  // -- Keys -------------------------------------------------------------------

  static const _keyQuality = 'quality_tier';
  static const _keyTheme = 'theme_mode';
  static const _keyShuffleEnabled = 'shuffle_enabled';
  static const _keyRepeatMode = 'repeat_mode';
  static const _keyLastTrackId = 'last_track_id';
  static const _keyLastPositionMs = 'last_position_ms';
  static const _keyLastQueue = 'last_queue';
  static const _keyLastQueueIndex = 'last_queue_index';
  static const _keyRecentSearches = 'recent_searches';
  static const _keyForceQuality = 'force_quality_no_fallback';
  static const _keyWifiOnlyLossless = 'wifi_only_lossless';
  static const _keyBufferDurationSeconds = 'buffer_duration_seconds';

  // -- Quality ----------------------------------------------------------------

  QualityTier get quality {
    final value = _prefs.getString(_keyQuality);
    if (value == null) return QualityTier.high;
    return QualityTier.fromApiValue(value) ?? QualityTier.high;
  }

  Future<void> setQuality(QualityTier tier) =>
      _prefs.setString(_keyQuality, tier.apiValue);

  // -- Force Quality (No Fallback) --------------------------------------------

  /// Whether to force the selected quality without fallback.
  /// When true, playback will fail if the selected quality is unavailable.
  bool get forceQuality => _prefs.getBool(_keyForceQuality) ?? false;

  Future<void> setForceQuality(bool force) =>
      _prefs.setBool(_keyForceQuality, force);

  // -- WiFi Only for Lossless -------------------------------------------------

  /// Whether to only stream lossless audio on WiFi.
  /// When true and on mobile data, automatically falls back to High quality.
  bool get wifiOnlyLossless => _prefs.getBool(_keyWifiOnlyLossless) ?? false;

  Future<void> setWifiOnlyLossless(bool value) =>
      _prefs.setBool(_keyWifiOnlyLossless, value);

  // -- Buffer Duration --------------------------------------------------------

  /// Buffer duration in seconds (how much audio to buffer before playback starts).
  /// Default is 30 seconds. Range: 5-120 seconds.
  int get bufferDurationSeconds =>
      _prefs.getInt(_keyBufferDurationSeconds) ?? 30;

  Future<void> setBufferDurationSeconds(int seconds) =>
      _prefs.setInt(_keyBufferDurationSeconds, seconds.clamp(5, 120));

  // -- Theme ------------------------------------------------------------------

  ThemeMode get themeMode {
    final value = _prefs.getString(_keyTheme);
    return switch (value) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      'system' => ThemeMode.system,
      _ => ThemeMode.dark,
    };
  }

  Future<void> setThemeMode(ThemeMode mode) {
    final value = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };
    return _prefs.setString(_keyTheme, value);
  }

  // -- Shuffle ----------------------------------------------------------------

  bool get shuffleEnabled => _prefs.getBool(_keyShuffleEnabled) ?? false;

  Future<void> setShuffleEnabled(bool enabled) =>
      _prefs.setBool(_keyShuffleEnabled, enabled);

  // -- Repeat Mode ------------------------------------------------------------

  /// Repeat mode: "off", "all", or "one"
  String get repeatMode => _prefs.getString(_keyRepeatMode) ?? 'off';

  Future<void> setRepeatMode(String mode) =>
      _prefs.setString(_keyRepeatMode, mode);

  // -- Resume Playback --------------------------------------------------------

  /// Last played track ID, or null if none.
  int? get lastTrackId => _prefs.getInt(_keyLastTrackId);

  Future<void> setLastTrackId(int? trackId) {
    if (trackId == null) {
      return _prefs.remove(_keyLastTrackId);
    }
    return _prefs.setInt(_keyLastTrackId, trackId);
  }

  /// Last playback position in milliseconds.
  int get lastPositionMs => _prefs.getInt(_keyLastPositionMs) ?? 0;

  Future<void> setLastPositionMs(int positionMs) =>
      _prefs.setInt(_keyLastPositionMs, positionMs);

  /// Last queue as JSON string of track data.
  String? get lastQueue => _prefs.getString(_keyLastQueue);

  Future<void> setLastQueue(String? queueJson) {
    if (queueJson == null) {
      return _prefs.remove(_keyLastQueue);
    }
    return _prefs.setString(_keyLastQueue, queueJson);
  }

  /// Index of the playing track in the last queue.
  int get lastQueueIndex => _prefs.getInt(_keyLastQueueIndex) ?? 0;

  Future<void> setLastQueueIndex(int index) =>
      _prefs.setInt(_keyLastQueueIndex, index);

  /// Clears all resume playback state.
  Future<void> clearResumeState() async {
    await _prefs.remove(_keyLastTrackId);
    await _prefs.remove(_keyLastPositionMs);
    await _prefs.remove(_keyLastQueue);
    await _prefs.remove(_keyLastQueueIndex);
  }

  // -- Recent Searches --------------------------------------------------------

  static const int _maxRecentSearches = 20;

  /// Returns the list of recent search queries, most recent first.
  List<String> get recentSearches {
    final json = _prefs.getString(_keyRecentSearches);
    if (json == null) return [];
    try {
      final list = jsonDecode(json) as List<dynamic>;
      return list.cast<String>();
    } catch (e) {
      debugPrint('[BitPerfect] Failed to parse recent searches: $e');
      return [];
    }
  }

  /// Adds a search query to the recent searches list.
  ///
  /// Deduplicates (moves existing to top) and caps at [_maxRecentSearches].
  Future<void> addRecentSearch(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return;

    final current = recentSearches;
    // Remove if already exists (will be re-added at top)
    current.remove(trimmed);
    // Add at the beginning
    current.insert(0, trimmed);
    // Cap at max
    final capped = current.take(_maxRecentSearches).toList();
    await _prefs.setString(_keyRecentSearches, jsonEncode(capped));
  }

  /// Removes a specific search query from recent searches.
  Future<void> removeRecentSearch(String query) async {
    final current = recentSearches;
    current.remove(query);
    await _prefs.setString(_keyRecentSearches, jsonEncode(current));
  }

  /// Clears all recent searches.
  Future<void> clearRecentSearches() => _prefs.remove(_keyRecentSearches);
}
