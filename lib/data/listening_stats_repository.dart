import 'package:hive_ce/hive_ce.dart';
import 'package:spotify_app/models/track.dart';

/// Aggregated listening statistics for a single track.
class TrackPlayStat {
  const TrackPlayStat({
    required this.track,
    required this.playCount,
    required this.listenMs,
  });

  final Track track;
  final int playCount;
  final int listenMs;
}

/// Aggregated listening statistics for a single artist.
class ArtistPlayStat {
  const ArtistPlayStat({
    required this.artistName,
    required this.playCount,
    required this.listenMs,
    required this.thumbnailUrl,
  });

  final String artistName;
  final int playCount;
  final int listenMs;
  final String thumbnailUrl;
}

/// Snapshot of persistent listening statistics ("Your Sound Capsule").
class ListeningStatsSnapshot {
  const ListeningStatsSnapshot({
    this.totalPlays = 0,
    this.totalListenMs = 0,
    this.uniqueTracksCount = 0,
    this.uniqueArtistsCount = 0,
    this.topTracks = const [],
    this.topArtists = const [],
  });

  final int totalPlays;
  final int totalListenMs;
  final int uniqueTracksCount;
  final int uniqueArtistsCount;
  final List<TrackPlayStat> topTracks;
  final List<ArtistPlayStat> topArtists;

  Duration get totalListenDuration => Duration(milliseconds: totalListenMs);
}

/// Hive CE storage for cumulative play counts and listening duration.
class ListeningStatsRepository {
  static const String boxName = 'listening_stats';
  static const String _summaryKey = '__summary__';
  static const String _trackPrefix = 'track:';
  static const String _artistPrefix = 'artist:';

  Box<Map<dynamic, dynamic>> get _box =>
      Hive.box<Map<dynamic, dynamic>>(boxName);

  static Future<void> openBox() async {
    if (!Hive.isBoxOpen(boxName)) {
      await Hive.openBox<Map<dynamic, dynamic>>(boxName);
    }
  }

  ListeningStatsSnapshot loadSnapshot({int topLimit = 5}) {
    final summary = _box.get(_summaryKey);
    final totalPlays = (summary?['totalPlays'] as int?) ?? 0;
    final totalListenMs = (summary?['totalListenMs'] as int?) ?? 0;

    final trackStats = <TrackPlayStat>[];
    final artistStats = <ArtistPlayStat>[];

    for (final entry in _box.toMap().entries) {
      final key = entry.key.toString();
      final val = entry.value;
      if (key.startsWith(_trackPrefix)) {
        trackStats.add(
          TrackPlayStat(
            track: Track.fromMap(val),
            playCount: (val['playCount'] as int?) ?? 0,
            listenMs: (val['listenMs'] as int?) ?? 0,
          ),
        );
      } else if (key.startsWith(_artistPrefix)) {
        final name = (val['artistName'] as String?) ?? '';
        if (name.isEmpty) continue;
        artistStats.add(
          ArtistPlayStat(
            artistName: name,
            playCount: (val['playCount'] as int?) ?? 0,
            listenMs: (val['listenMs'] as int?) ?? 0,
            thumbnailUrl: (val['thumbnailUrl'] as String?) ?? '',
          ),
        );
      }
    }

    trackStats.sort((a, b) {
      final byCount = b.playCount.compareTo(a.playCount);
      return byCount != 0 ? byCount : b.listenMs.compareTo(a.listenMs);
    });

    artistStats.sort((a, b) {
      final byCount = b.playCount.compareTo(a.playCount);
      return byCount != 0 ? byCount : b.listenMs.compareTo(a.listenMs);
    });

    return ListeningStatsSnapshot(
      totalPlays: totalPlays,
      totalListenMs: totalListenMs,
      uniqueTracksCount: trackStats.length,
      uniqueArtistsCount: artistStats.length,
      topTracks: trackStats.take(topLimit).toList(growable: false),
      topArtists: artistStats.take(topLimit).toList(growable: false),
    );
  }

  Future<void> recordPlay(Track track) async {
    if (track.id.isEmpty) return;

    final summary = Map<dynamic, dynamic>.from(_box.get(_summaryKey) ?? {});
    summary['totalPlays'] = ((summary['totalPlays'] as int?) ?? 0) + 1;
    await _box.put(_summaryKey, summary);

    final trackKey = '$_trackPrefix${track.id}';
    final existingTrack = _box.get(trackKey);
    final updatedTrack = track.toMap()
      ..['playCount'] = ((existingTrack?['playCount'] as int?) ?? 0) + 1
      ..['listenMs'] = (existingTrack?['listenMs'] as int?) ?? 0
      ..['lastPlayedAtMs'] = DateTime.now().millisecondsSinceEpoch;
    await _box.put(trackKey, updatedTrack);

    final artistKeyName = _normalizeArtistKey(track.artist);
    if (artistKeyName.isNotEmpty) {
      final artistKey = '$_artistPrefix$artistKeyName';
      final existingArtist = _box.get(artistKey);
      final thumb = track.thumbnailUrl.isNotEmpty
          ? track.thumbnailUrl
          : ((existingArtist?['thumbnailUrl'] as String?) ?? '');
      await _box.put(artistKey, {
        'artistName': track.artist.trim(),
        'playCount': ((existingArtist?['playCount'] as int?) ?? 0) + 1,
        'listenMs': (existingArtist?['listenMs'] as int?) ?? 0,
        'thumbnailUrl': thumb,
      });
    }
  }

  Future<void> addListenTime(Track track, int deltaMs) async {
    if (track.id.isEmpty || deltaMs <= 0) return;

    final summary = Map<dynamic, dynamic>.from(_box.get(_summaryKey) ?? {});
    summary['totalListenMs'] =
        ((summary['totalListenMs'] as int?) ?? 0) + deltaMs;
    await _box.put(_summaryKey, summary);

    final trackKey = '$_trackPrefix${track.id}';
    final existingTrack = _box.get(trackKey);
    final updatedTrack = track.toMap()
      ..['playCount'] = (existingTrack?['playCount'] as int?) ?? 1
      ..['listenMs'] = ((existingTrack?['listenMs'] as int?) ?? 0) + deltaMs
      ..['lastPlayedAtMs'] = DateTime.now().millisecondsSinceEpoch;
    await _box.put(trackKey, updatedTrack);

    final artistKeyName = _normalizeArtistKey(track.artist);
    if (artistKeyName.isNotEmpty) {
      final artistKey = '$_artistPrefix$artistKeyName';
      final existingArtist = _box.get(artistKey);
      final thumb = track.thumbnailUrl.isNotEmpty
          ? track.thumbnailUrl
          : ((existingArtist?['thumbnailUrl'] as String?) ?? '');
      await _box.put(artistKey, {
        'artistName': track.artist.trim(),
        'playCount': (existingArtist?['playCount'] as int?) ?? 1,
        'listenMs': ((existingArtist?['listenMs'] as int?) ?? 0) + deltaMs,
        'thumbnailUrl': thumb,
      });
    }
  }

  String _normalizeArtistKey(String artist) => artist.trim().toLowerCase();

  Future<void> clear() async => _box.clear();
}
