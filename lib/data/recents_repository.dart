import 'package:hive_ce/hive_ce.dart';
import 'package:spotify_app/models/track.dart';

/// Hive CE storage for recently played tracks (most recent first).
class RecentsRepository {
  static const String boxName = 'recently_played';
  static const int maxItems = 24;

  Box<Map<dynamic, dynamic>> get _box => Hive.box<Map<dynamic, dynamic>>(boxName);

  static Future<void> openBox() async {
    if (!Hive.isBoxOpen(boxName)) {
      await Hive.openBox<Map<dynamic, dynamic>>(boxName);
    }
  }

  List<Track> getAll() {
    final entries = _box.values.toList();
    entries.sort((a, b) {
      final aTs = (a['playedAtMs'] as int?) ?? 0;
      final bTs = (b['playedAtMs'] as int?) ?? 0;
      return bTs.compareTo(aTs);
    });
    return entries.map(Track.fromMap).toList(growable: false);
  }

  Future<void> record(Track track) async {
    if (track.id.isEmpty) return;
    final payload = track.toMap()
      ..['playedAtMs'] = DateTime.now().millisecondsSinceEpoch;
    await _box.put(track.id, payload);

    if (_box.length > maxItems) {
      final entries = _box.toMap().entries.toList()
        ..sort((a, b) {
          final aTs = (a.value['playedAtMs'] as int?) ?? 0;
          final bTs = (b.value['playedAtMs'] as int?) ?? 0;
          return bTs.compareTo(aTs);
        });
      for (final stale in entries.skip(maxItems)) {
        await _box.delete(stale.key);
      }
    }
  }

  Future<void> clear() async => _box.clear();
}
