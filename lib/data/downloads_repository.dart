import 'dart:io';

import 'package:hive_ce/hive_ce.dart';
import 'package:spotify_app/models/track.dart';

/// Metadata entry for a locally downloaded track.
class DownloadedTrackEntry {
  const DownloadedTrackEntry({
    required this.track,
    required this.localPath,
    required this.fileSizeBytes,
    required this.downloadedAtMs,
  });

  final Track track;
  final String localPath;
  final int fileSizeBytes;
  final int downloadedAtMs;
}

/// Hive CE storage + local audio file manager for offline downloads.
class DownloadsRepository {
  DownloadsRepository({Directory? directoryOverride})
      : _directoryOverride = directoryOverride;

  static const String boxName = 'downloaded_tracks';
  final Directory? _directoryOverride;

  Box<Map<dynamic, dynamic>> get _box =>
      Hive.box<Map<dynamic, dynamic>>(boxName);

  static Future<void> openBox() async {
    if (!Hive.isBoxOpen(boxName)) {
      await Hive.openBox<Map<dynamic, dynamic>>(boxName);
    }
  }

  /// Resolves and ensures the persistent directory where audio files are saved.
  Future<Directory> ensureDownloadsDirectory() async {
    if (_directoryOverride != null) {
      if (!await _directoryOverride.exists()) {
        await _directoryOverride.create(recursive: true);
      }
      return _directoryOverride;
    }

    final boxPath = _box.path;
    final baseDir = boxPath != null && boxPath.isNotEmpty
        ? File(boxPath).parent
        : Directory.systemTemp;
    final dir = Directory('${baseDir.path}${Platform.pathSeparator}downloads');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  List<DownloadedTrackEntry> getAll() {
    final entries = <DownloadedTrackEntry>[];
    for (final raw in _box.values) {
      final path = (raw['localPath'] as String?) ?? '';
      if (path.isEmpty || !File(path).existsSync()) {
        continue;
      }
      entries.add(
        DownloadedTrackEntry(
          track: Track.fromMap(raw),
          localPath: path,
          fileSizeBytes: (raw['fileSizeBytes'] as int?) ?? 0,
          downloadedAtMs: (raw['downloadedAtMs'] as int?) ?? 0,
        ),
      );
    }
    entries.sort((a, b) => b.downloadedAtMs.compareTo(a.downloadedAtMs));
    return entries;
  }

  String? getLocalFilePath(String trackId) {
    if (trackId.isEmpty || !Hive.isBoxOpen(boxName)) return null;
    final raw = _box.get(trackId);
    if (raw == null) return null;
    final path = (raw['localPath'] as String?) ?? '';
    if (path.isEmpty || !File(path).existsSync()) {
      return null;
    }
    return path;
  }

  bool isDownloaded(String trackId) => getLocalFilePath(trackId) != null;

  int totalSizeBytes() {
    var total = 0;
    for (final entry in getAll()) {
      total += entry.fileSizeBytes;
    }
    return total;
  }

  Future<void> saveDownload({
    required Track track,
    required String localPath,
    required int fileSizeBytes,
  }) async {
    final payload = track.toMap()
      ..['localPath'] = localPath
      ..['fileSizeBytes'] = fileSizeBytes
      ..['downloadedAtMs'] = DateTime.now().millisecondsSinceEpoch;
    await _box.put(track.id, payload);
  }

  Future<void> remove(String trackId) async {
    final raw = _box.get(trackId);
    if (raw != null) {
      final path = (raw['localPath'] as String?) ?? '';
      if (path.isNotEmpty) {
        final file = File(path);
        if (await file.exists()) {
          await file.delete();
        }
      }
    }
    await _box.delete(trackId);
  }

  Future<void> clear() async {
    for (final raw in _box.values) {
      final path = (raw['localPath'] as String?) ?? '';
      if (path.isNotEmpty) {
        final file = File(path);
        if (await file.exists()) {
          await file.delete();
        }
      }
    }
    await _box.clear();
  }
}
