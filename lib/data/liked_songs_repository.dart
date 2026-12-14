import 'package:hive_ce/hive_ce.dart';
import 'package:spotify_app/models/track.dart';

/// Hive CE storage for Liked Songs.
///
/// Stores only track metadata and watch URLs (never ephemeral stream URLs).
class LikedSongsRepository {
  static const String boxName = 'liked_songs';

  Box<Map<dynamic, dynamic>> get _box => Hive.box<Map<dynamic, dynamic>>(boxName);

  static Future<void> openBox() async {
    if (!Hive.isBoxOpen(boxName)) {
      await Hive.openBox<Map<dynamic, dynamic>>(boxName);
    }
  }

  List<Track> getAll() {
    final entries = _box.values.toList();
    entries.sort((a, b) {
      final aTs = (a['likedAtMs'] as int?) ?? 0;
      final bTs = (b['likedAtMs'] as int?) ?? 0;
      return bTs.compareTo(aTs);
    });
    return entries.map(Track.fromMap).toList(growable: false);
  }

  bool isLiked(String trackId) {
    if (trackId.isEmpty) return false;
    return _box.containsKey(trackId);
  }

  Future<bool> toggle(Track track) async {
    if (isLiked(track.id)) {
      await _box.delete(track.id);
      return false;
    } else {
      final payload = track.toMap()
        ..['likedAtMs'] = DateTime.now().millisecondsSinceEpoch;
      await _box.put(track.id, payload);
      return true;
    }
  }

  Future<void> remove(String trackId) async {
    await _box.delete(trackId);
  }
}
