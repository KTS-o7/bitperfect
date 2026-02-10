import 'package:hive_flutter/hive_flutter.dart';
import 'package:uuid/uuid.dart';

import 'package:bitperfect/features/search/domain/track.dart';

/// A track within a playlist, with metadata about when it was added.
class PlaylistTrack {
  PlaylistTrack({required this.track, DateTime? addedAt})
    : addedAt = addedAt ?? DateTime.now();

  final Track track;
  final DateTime addedAt;

  Map<String, dynamic> toJson() => {
    'track': track.toJson(),
    'addedAt': addedAt.millisecondsSinceEpoch,
  };

  factory PlaylistTrack.fromJson(Map<String, dynamic> json) {
    return PlaylistTrack(
      track: Track.fromJson(json['track'] as Map<String, dynamic>),
      addedAt: DateTime.fromMillisecondsSinceEpoch(json['addedAt'] as int),
    );
  }
}

/// A user-created playlist stored locally.
class Playlist {
  Playlist({
    String? id,
    required this.name,
    this.description,
    List<PlaylistTrack>? tracks,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) : id = id ?? const Uuid().v4(),
       tracks = tracks ?? [],
       createdAt = createdAt ?? DateTime.now(),
       updatedAt = updatedAt ?? DateTime.now();

  final String id;
  String name;
  String? description;
  List<PlaylistTrack> tracks;
  final DateTime createdAt;
  DateTime updatedAt;

  int get trackCount => tracks.length;

  /// Total duration in seconds.
  int get totalDuration => tracks.fold(0, (sum, pt) => sum + pt.track.duration);

  /// Formatted duration string (e.g., "1 hr 23 min").
  String get formattedDuration {
    final total = totalDuration;
    final hours = total ~/ 3600;
    final minutes = (total % 3600) ~/ 60;

    if (hours > 0) {
      return '$hours hr ${minutes > 0 ? '$minutes min' : ''}';
    }
    return '$minutes min';
  }

  /// Cover art ID from the first track (if available).
  String? get coverArtId =>
      tracks.isNotEmpty ? tracks.first.track.coverArtId : null;

  /// Cover art IDs for mosaic (up to 4 unique).
  List<String> get mosaicCoverArtIds {
    final seen = <String>{};
    final ids = <String>[];
    for (final pt in tracks) {
      final id = pt.track.coverArtId;
      if (id != null && !seen.contains(id)) {
        seen.add(id);
        ids.add(id);
        if (ids.length >= 4) break;
      }
    }
    return ids;
  }

  bool containsTrack(int trackId) => tracks.any((pt) => pt.track.id == trackId);

  void addTrack(Track track) {
    if (!containsTrack(track.id)) {
      tracks.add(PlaylistTrack(track: track));
      updatedAt = DateTime.now();
    }
  }

  void removeTrack(int trackId) {
    tracks.removeWhere((pt) => pt.track.id == trackId);
    updatedAt = DateTime.now();
  }

  void reorderTracks(int oldIndex, int newIndex) {
    if (oldIndex < newIndex) {
      newIndex -= 1;
    }
    final item = tracks.removeAt(oldIndex);
    tracks.insert(newIndex, item);
    updatedAt = DateTime.now();
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'description': description,
    'tracks': tracks.map((pt) => pt.toJson()).toList(),
    'createdAt': createdAt.millisecondsSinceEpoch,
    'updatedAt': updatedAt.millisecondsSinceEpoch,
  };

  factory Playlist.fromJson(Map<String, dynamic> json) {
    return Playlist(
      id: json['id'] as String,
      name: json['name'] as String,
      description: json['description'] as String?,
      tracks: (json['tracks'] as List<dynamic>)
          .map((t) => PlaylistTrack.fromJson(t as Map<String, dynamic>))
          .toList(),
      createdAt: DateTime.fromMillisecondsSinceEpoch(json['createdAt'] as int),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(json['updatedAt'] as int),
    );
  }
}

/// Hive type adapter for [Playlist].
///
/// Stores the playlist as JSON string for flexibility.
/// Type ID: 12
class PlaylistAdapter extends TypeAdapter<Playlist> {
  @override
  final int typeId = 12;

  @override
  Playlist read(BinaryReader reader) {
    final json = reader.readMap().cast<String, dynamic>();
    return Playlist.fromJson(json);
  }

  @override
  void write(BinaryWriter writer, Playlist obj) {
    writer.writeMap(obj.toJson());
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PlaylistAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
