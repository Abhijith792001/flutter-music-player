import 'package:hive_ce/hive_ce.dart';
import 'package:spotify_app/models/local_playlist.dart';
import 'package:spotify_app/models/track.dart';

/// Hive CE storage for local playlists.
class PlaylistsRepository {
  static const String boxName = 'local_playlists';

  Box<Map<dynamic, dynamic>> get _box => Hive.box<Map<dynamic, dynamic>>(boxName);

  static Future<void> openBox() async {
    if (!Hive.isBoxOpen(boxName)) {
      await Hive.openBox<Map<dynamic, dynamic>>(boxName);
    }
  }

  List<LocalPlaylist> getAll() {
    final list = _box.values.map(LocalPlaylist.fromMap).toList();
    list.sort((a, b) => b.updatedAtMs.compareTo(a.updatedAtMs));
    return list;
  }

  LocalPlaylist? getById(String id) {
    final raw = _box.get(id);
    if (raw == null) return null;
    return LocalPlaylist.fromMap(raw);
  }

  Future<LocalPlaylist> create({
    required String name,
    List<Track> tracks = const [],
    String? sourceUrl,
    String? coverUrl,
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final id = 'pl_$now';
    final playlist = LocalPlaylist(
      id: id,
      name: name.trim().isEmpty ? 'My Playlist' : name.trim(),
      tracks: List<Track>.unmodifiable(tracks),
      createdAtMs: now,
      updatedAtMs: now,
      sourceUrl: sourceUrl,
      coverUrl: coverUrl,
    );
    await _box.put(id, playlist.toMap());
    return playlist;
  }

  Future<void> rename(String id, String newName) async {
    final existing = getById(id);
    if (existing == null) return;
    final trimmed = newName.trim();
    if (trimmed.isEmpty) return;
    final updated = existing.copyWith(
      name: trimmed,
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    await _box.put(id, updated.toMap());
  }

  Future<void> delete(String id) async {
    await _box.delete(id);
  }

  Future<bool> addTrack(String playlistId, Track track) async {
    final existing = getById(playlistId);
    if (existing == null) return false;
    if (existing.tracks.any((t) => t.id == track.id)) return false;
    final updated = existing.copyWith(
      tracks: [...existing.tracks, track],
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    await _box.put(playlistId, updated.toMap());
    return true;
  }

  Future<void> removeTrack(String playlistId, String trackId) async {
    final existing = getById(playlistId);
    if (existing == null) return;
    final updated = existing.copyWith(
      tracks: existing.tracks.where((t) => t.id != trackId).toList(),
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    await _box.put(playlistId, updated.toMap());
  }
}
