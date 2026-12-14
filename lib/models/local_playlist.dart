import 'package:flutter/foundation.dart';
import 'package:spotify_app/models/track.dart';

/// Locally stored user playlist persisted in Hive CE.
///
/// Only stores [Track] metadata and watch URLs—never ephemeral stream URLs.
@immutable
class LocalPlaylist {
  const LocalPlaylist({
    required this.id,
    required this.name,
    this.tracks = const [],
    required this.createdAtMs,
    required this.updatedAtMs,
    this.sourceUrl,
    this.coverUrl,
  });

  final String id;
  final String name;
  final List<Track> tracks;
  final int createdAtMs;
  final int updatedAtMs;
  final String? sourceUrl;
  final String? coverUrl;

  String get displayCoverUrl {
    if (coverUrl != null && coverUrl!.isNotEmpty) return coverUrl!;
    for (final track in tracks) {
      if (track.thumbnailUrl.isNotEmpty) return track.thumbnailUrl;
    }
    return '';
  }

  LocalPlaylist copyWith({
    String? id,
    String? name,
    List<Track>? tracks,
    int? createdAtMs,
    int? updatedAtMs,
    String? sourceUrl,
    String? coverUrl,
  }) {
    return LocalPlaylist(
      id: id ?? this.id,
      name: name ?? this.name,
      tracks: tracks ?? this.tracks,
      createdAtMs: createdAtMs ?? this.createdAtMs,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
      sourceUrl: sourceUrl ?? this.sourceUrl,
      coverUrl: coverUrl ?? this.coverUrl,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'tracks': tracks.map((t) => t.toMap()).toList(growable: false),
        'createdAtMs': createdAtMs,
        'updatedAtMs': updatedAtMs,
        'sourceUrl': sourceUrl,
        'coverUrl': coverUrl,
      };

  factory LocalPlaylist.fromMap(Map<dynamic, dynamic> map) {
    final rawTracks = map['tracks'];
    final tracks = <Track>[];
    if (rawTracks is List) {
      for (final item in rawTracks) {
        if (item is Map) {
          tracks.add(Track.fromMap(item));
        }
      }
    }
    return LocalPlaylist(
      id: (map['id'] as String?) ?? '',
      name: (map['name'] as String?) ?? 'Untitled Playlist',
      tracks: tracks,
      createdAtMs: (map['createdAtMs'] as int?) ?? 0,
      updatedAtMs: (map['updatedAtMs'] as int?) ?? 0,
      sourceUrl: map['sourceUrl'] as String?,
      coverUrl: map['coverUrl'] as String?,
    );
  }
}
