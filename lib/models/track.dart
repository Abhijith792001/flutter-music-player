import 'package:flutter/foundation.dart';

/// Immutable representation of a playable music track.
///
/// Stream URLs are intentionally excluded because they expire within hours;
/// always resolve via `MusicSource.resolveAudioUrl` right before playback.
@immutable
class Track {
  const Track({
    required this.id,
    required this.title,
    required this.artist,
    required this.thumbnailUrl,
    required this.duration,
    required this.trackUrl,
  });

  final String id;
  final String title;
  final String artist;
  final String thumbnailUrl;
  final Duration duration;
  final String trackUrl;

  String get formattedDuration {
    final totalSeconds = duration.inSeconds;
    if (totalSeconds <= 0) return '';
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;
    final mm = hours > 0 ? minutes.toString().padLeft(2, '0') : '$minutes';
    final ss = seconds.toString().padLeft(2, '0');
    return hours > 0 ? '$hours:$mm:$ss' : '$mm:$ss';
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'artist': artist,
        'thumbnailUrl': thumbnailUrl,
        'durationSeconds': duration.inSeconds,
        'trackUrl': trackUrl,
      };

  factory Track.fromMap(Map<dynamic, dynamic> map) {
    return Track(
      id: (map['id'] as String?) ?? '',
      title: (map['title'] as String?) ?? 'Unknown Title',
      artist: (map['artist'] as String?) ?? 'Unknown Artist',
      thumbnailUrl: (map['thumbnailUrl'] as String?) ?? '',
      duration: Duration(seconds: (map['durationSeconds'] as int?) ?? 0),
      trackUrl: (map['trackUrl'] as String?) ?? '',
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Track && runtimeType == other.runtimeType && id == other.id && trackUrl == other.trackUrl;

  @override
  int get hashCode => Object.hash(id, trackUrl);
}
