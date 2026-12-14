import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spotify_app/data/downloads_repository.dart';
import 'package:spotify_app/data/music_source.dart';
import 'package:spotify_app/models/track.dart';
import 'package:spotify_app/providers/music_source_provider.dart';

final downloadsRepositoryProvider = Provider<DownloadsRepository>((ref) {
  return DownloadsRepository();
});

@immutable
class ActiveDownload {
  const ActiveDownload({
    required this.track,
    required this.progress,
    this.statusLabel = 'Downloading...',
  });

  final Track track;
  final double progress;
  final String statusLabel;

  ActiveDownload copyWith({double? progress, String? statusLabel}) {
    return ActiveDownload(
      track: track,
      progress: progress ?? this.progress,
      statusLabel: statusLabel ?? this.statusLabel,
    );
  }
}

@immutable
class DownloadsState {
  const DownloadsState({
    this.entries = const [],
    this.activeDownloads = const {},
    this.totalBytes = 0,
    this.errorMessage,
  });

  final List<DownloadedTrackEntry> entries;
  final Map<String, ActiveDownload> activeDownloads;
  final int totalBytes;
  final String? errorMessage;

  List<Track> get tracks => entries.map((e) => e.track).toList(growable: false);

  List<ActiveDownload> get activeList =>
      activeDownloads.values.toList(growable: false);

  bool isDownloaded(String trackId) =>
      entries.any((e) => e.track.id == trackId);

  bool isDownloading(String trackId) => activeDownloads.containsKey(trackId);

  double? progressFor(String trackId) => activeDownloads[trackId]?.progress;

  String get formattedTotalSize {
    if (totalBytes <= 0) return '0 MB';
    final mb = totalBytes / (1024 * 1024);
    if (mb < 1) {
      final kb = (totalBytes / 1024).round();
      return '$kb KB';
    }
    if (mb >= 1024) {
      return '${(mb / 1024).toStringAsFixed(2)} GB';
    }
    return '${mb.toStringAsFixed(1)} MB';
  }

  DownloadsState copyWith({
    List<DownloadedTrackEntry>? entries,
    Map<String, ActiveDownload>? activeDownloads,
    int? totalBytes,
    String? errorMessage,
    bool clearError = false,
  }) {
    return DownloadsState(
      entries: entries ?? this.entries,
      activeDownloads: activeDownloads ?? this.activeDownloads,
      totalBytes: totalBytes ?? this.totalBytes,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class DownloadsNotifier extends StateNotifier<DownloadsState> {
  DownloadsNotifier(this._repo, this._source) : super(const DownloadsState()) {
    _reload();
  }

  static const int _chunkSizeBytes = 1024 * 1024; // 1 MB chunks for YouTube CDN

  final DownloadsRepository _repo;
  final MusicSource _source;
  final Set<String> _inFlight = {};

  void _reload() {
    final entries = _repo.getAll();
    var total = 0;
    for (final e in entries) {
      total += e.fileSizeBytes;
    }
    state = state.copyWith(entries: entries, totalBytes: total);
  }

  String _safeFileStem(String trackId) =>
      trackId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');

  Future<bool> downloadTrack(Track track) async {
    if (track.id.isEmpty || track.trackUrl.trim().isEmpty) return false;
    if (_repo.isDownloaded(track.id) || _inFlight.contains(track.id)) {
      return true;
    }

    _inFlight.add(track.id);
    _setProgress(track, 0.02, statusLabel: 'Preparing stream...');

    File? partFile;
    try {
      final dir = await _repo.ensureDownloadsDirectory();
      final stem = _safeFileStem(track.id);
      partFile = File('${dir.path}${Platform.pathSeparator}$stem.part');
      final finalFile = File('${dir.path}${Platform.pathSeparator}$stem.m4a');

      final candidates = await _source.resolveAudioCandidates(track.trackUrl);
      final headers = _source.streamHeaders;
      _setProgress(track, 0.05, statusLabel: 'Downloading...');

      final savedBytes = await _downloadFirstWorkingCandidate(
        track: track,
        candidates: candidates,
        headers: headers,
        partFile: partFile,
      );

      if (await finalFile.exists()) {
        await finalFile.delete();
      }
      await partFile.rename(finalFile.path);

      await _repo.saveDownload(
        track: track,
        localPath: finalFile.path,
        fileSizeBytes: savedBytes,
      );
      _clearProgress(track.id);
      _reload();
      return true;
    } catch (e) {
      debugPrint('[DownloadsNotifier] Download failed for ${track.title}: $e');
      if (partFile != null && await partFile.exists()) {
        await partFile.delete();
      }
      final detail = e is MusicSourceException
          ? e.message
          : 'Failed to download "${track.title}" ($e).';
      _clearProgress(track.id, errorMessage: detail);
      return false;
    } finally {
      _inFlight.remove(track.id);
    }
  }

  Future<int> _downloadFirstWorkingCandidate({
    required Track track,
    required List<String> candidates,
    required Map<String, String>? headers,
    required File partFile,
  }) async {
    Object? lastError;
    for (final url in candidates) {
      try {
        return await _downloadUrl(
          track: track,
          url: url,
          headers: headers,
          partFile: partFile,
        );
      } catch (e) {
        lastError = e;
        if (headers != null) {
          try {
            return await _downloadUrl(
              track: track,
              url: url,
              headers: null,
              partFile: partFile,
            );
          } catch (e2) {
            lastError = e2;
          }
        }
      }
    }
    throw lastError ?? Exception('No downloadable audio stream available.');
  }

  Future<int> _downloadUrl({
    required Track track,
    required String url,
    required Map<String, String>? headers,
    required File partFile,
  }) async {
    final client = HttpClient();
    final customUa = headers?['user-agent'] ?? headers?['User-Agent'];
    if (customUa != null && customUa.isNotEmpty) {
      client.userAgent = customUa;
    }

    try {
      final uri = Uri.parse(url);
      final totalLength = await _probeContentLength(client, uri, headers);

      if (partFile.existsSync()) {
        await partFile.delete();
      }
      final sink = partFile.openWrite();
      var received = 0;

      try {
        if (totalLength != null && totalLength > 0) {
          // Chunked byte-range download avoids YouTube CDN throttling and keeps
          // progress smooth.
          while (received < totalLength) {
            final end = (received + _chunkSizeBytes - 1 < totalLength)
                ? received + _chunkSizeBytes - 1
                : totalLength - 1;
            final req = await client.getUrl(uri);
            headers?.forEach((k, v) => req.headers.set(k, v));
            req.headers.set(HttpHeaders.rangeHeader, 'bytes=$received-$end');
            final res = await req.close();
            if (res.statusCode != 200 && res.statusCode != 206) {
              throw HttpException('HTTP ${res.statusCode}');
            }
            await for (final chunk in res) {
              sink.add(chunk);
              received += chunk.length;
              _setProgress(
                track,
                (received / totalLength).clamp(0.05, 0.99),
              );
            }
            if (res.statusCode == 200) {
              // Server returned full body instead of partial range.
              break;
            }
          }
        } else {
          final req = await client.getUrl(uri);
          headers?.forEach((k, v) => req.headers.set(k, v));
          final res = await req.close();
          if (res.statusCode < 200 || res.statusCode >= 300) {
            throw HttpException('HTTP ${res.statusCode}');
          }
          final contentLen = res.contentLength;
          await for (final chunk in res) {
            sink.add(chunk);
            received += chunk.length;
            if (contentLen > 0) {
              _setProgress(
                track,
                (received / contentLen).clamp(0.05, 0.99),
              );
            }
          }
        }
        await sink.flush();
      } finally {
        await sink.close();
      }

      if (received <= 0) {
        throw Exception('Downloaded file was empty.');
      }
      return received;
    } finally {
      client.close();
    }
  }

  Future<int?> _probeContentLength(
    HttpClient client,
    Uri uri,
    Map<String, String>? headers,
  ) async {
    try {
      final headReq = await client.headUrl(uri);
      headers?.forEach((k, v) => headReq.headers.set(k, v));
      final headRes = await headReq.close();
      await headRes.drain<void>();
      if (headRes.statusCode >= 200 &&
          headRes.statusCode < 300 &&
          headRes.contentLength > 0) {
        return headRes.contentLength;
      }
    } catch (_) {
      // Fallback to direct GET if HEAD is blocked.
    }
    return null;
  }

  /// Downloads all tracks in [tracks] that are not yet stored offline.
  Future<int> downloadTracks(List<Track> tracks) async {
    var count = 0;
    final pending = tracks
        .where((t) => !_repo.isDownloaded(t.id) && !_inFlight.contains(t.id))
        .toList();
    if (pending.isEmpty) return 0;

    var cursor = 0;
    Future<void> worker() async {
      while (cursor < pending.length) {
        final track = pending[cursor++];
        final ok = await downloadTrack(track);
        if (ok) count++;
      }
    }

    await Future.wait([worker(), if (pending.length > 1) worker()]);
    return count;
  }

  Future<void> removeDownload(String trackId) async {
    await _repo.remove(trackId);
    _reload();
  }

  Future<void> clearAll() async {
    await _repo.clear();
    _reload();
  }

  void clearError() {
    state = state.copyWith(clearError: true);
  }

  void _setProgress(Track track, double progress, {String? statusLabel}) {
    final prev = state.activeDownloads[track.id];
    if (prev != null &&
        statusLabel == null &&
        (progress - prev.progress) < 0.03) {
      return;
    }
    final updated = Map<String, ActiveDownload>.from(state.activeDownloads)
      ..[track.id] = ActiveDownload(
        track: track,
        progress: progress,
        statusLabel: statusLabel ?? prev?.statusLabel ?? 'Downloading...',
      );
    state = state.copyWith(activeDownloads: updated, clearError: true);
  }

  void _clearProgress(String trackId, {String? errorMessage}) {
    final updated = Map<String, ActiveDownload>.from(state.activeDownloads)
      ..remove(trackId);
    state = state.copyWith(
      activeDownloads: updated,
      errorMessage: errorMessage,
      clearError: errorMessage == null,
    );
  }
}

final downloadsProvider =
    StateNotifierProvider<DownloadsNotifier, DownloadsState>((ref) {
  return DownloadsNotifier(
    ref.watch(downloadsRepositoryProvider),
    ref.watch(musicSourceProvider),
  );
});

final isTrackDownloadedProvider = Provider.family<bool, String>((ref, trackId) {
  return ref.watch(
    downloadsProvider.select((s) => s.isDownloaded(trackId)),
  );
});

final trackDownloadProgressProvider =
    Provider.family<double?, String>((ref, trackId) {
  return ref.watch(
    downloadsProvider.select((s) => s.progressFor(trackId)),
  );
});
