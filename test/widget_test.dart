import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spotify_app/data/downloads_repository.dart';
import 'package:spotify_app/data/listening_stats_repository.dart';
import 'package:spotify_app/data/session_repository.dart';
import 'package:spotify_app/models/local_playlist.dart';
import 'package:spotify_app/models/track.dart';
import 'package:spotify_app/providers/liked_songs_provider.dart';
import 'package:spotify_app/providers/profile_provider.dart';

void main() {
  test('Track formats duration and serializes without stream URLs', () {
    const track = Track(
      id: 'abc123',
      title: 'Midnight City',
      artist: 'M83',
      thumbnailUrl: 'https://example.com/art.jpg',
      duration: Duration(minutes: 4, seconds: 3),
      trackUrl: 'https://www.youtube.com/watch?v=abc123',
    );

    expect(track.formattedDuration, '4:03');

    final map = track.toMap();
    expect(map.containsKey('streamUrl'), isFalse);
    expect(Track.fromMap(map), equals(track));
  });

  test('LocalPlaylist round-trips tracks without storing stream URLs', () {
    const track = Track(
      id: 't1',
      title: 'Starlight',
      artist: 'Muse',
      thumbnailUrl: 'https://example.com/star.jpg',
      duration: Duration(minutes: 4),
      trackUrl: 'https://www.youtube.com/watch?v=t1',
    );
    const playlist = LocalPlaylist(
      id: 'pl_1',
      name: 'Night Drive',
      tracks: [track],
      createdAtMs: 1000,
      updatedAtMs: 2000,
    );

    expect(playlist.displayCoverUrl, 'https://example.com/star.jpg');
    final restored = LocalPlaylist.fromMap(playlist.toMap());
    expect(restored.id, 'pl_1');
    expect(restored.name, 'Night Drive');
    expect(restored.tracks, [track]);
  });

  test('SessionRepository persists and restores track, position, and modes',
      () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final repo = SessionRepository(prefs);

    const track = Track(
      id: 'xyz789',
      title: 'Resonance',
      artist: 'HOME',
      thumbnailUrl: 'https://example.com/res.jpg',
      duration: Duration(minutes: 3, seconds: 32),
      trackUrl: 'https://www.youtube.com/watch?v=xyz789',
    );

    await repo.saveTrackAndPosition(
      track: track,
      position: const Duration(seconds: 74),
      sourceLabel: 'Liked Songs',
    );
    await repo.saveModes(
      shuffleEnabled: true,
      repeatMode: PlayerRepeatMode.one,
      autoplayEnabled: false,
    );

    final restored = repo.load();
    expect(restored.track, equals(track));
    expect(restored.position, const Duration(seconds: 74));
    expect(restored.sourceLabel, 'Liked Songs');
    expect(restored.shuffleEnabled, isTrue);
    expect(restored.repeatMode, PlayerRepeatMode.one);
    expect(restored.autoplayEnabled, isFalse);
  });

  test('ProfileNotifier defaults to Abhijith and persists updates', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);

    final initial = container.read(profileProvider);
    expect(initial.displayName, 'Abhijith');
    expect(initial.initial, 'A');
    expect(initial.planLabel, 'Platinum Customer');
    expect(initial.validityLabel, 'Lifetime');

    await container.read(profileProvider.notifier).updateDisplayName('Abhi');
    final updated = container.read(profileProvider);
    expect(updated.displayName, 'Abhi');
    expect(updated.planLabel, 'Platinum Customer');
  });

  test('DownloadsRepository tracks offline files and removes them cleanly',
      () async {
    final tempDir = await Directory.systemTemp.createTemp('spotify_dl_test_');
    Hive.init(tempDir.path);
    await DownloadsRepository.openBox();
    addTearDown(() async {
      await Hive.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    final repo = DownloadsRepository(directoryOverride: tempDir);
    const track = Track(
      id: 'dl1',
      title: 'Offline Song',
      artist: 'Test Artist',
      thumbnailUrl: '',
      duration: Duration(minutes: 3),
      trackUrl: 'https://www.youtube.com/watch?v=dl1',
    );

    final audioFile = File('${tempDir.path}${Platform.pathSeparator}dl1.m4a');
    await audioFile.writeAsBytes(const [1, 2, 3, 4, 5]);
    await repo.saveDownload(
      track: track,
      localPath: audioFile.path,
      fileSizeBytes: 5,
    );

    expect(repo.isDownloaded('dl1'), isTrue);
    expect(repo.getLocalFilePath('dl1'), audioFile.path);
    expect(repo.totalSizeBytes(), 5);

    await repo.remove('dl1');
    expect(repo.isDownloaded('dl1'), isFalse);
    expect(await audioFile.exists(), isFalse);
  });

  test('ListeningStatsRepository aggregates plays, time, and top rankings',
      () async {
    final tempDir = await Directory.systemTemp.createTemp('spotify_stats_test_');
    Hive.init(tempDir.path);
    await ListeningStatsRepository.openBox();
    addTearDown(() async {
      await Hive.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    final repo = ListeningStatsRepository();
    const trackA = Track(
      id: 's1',
      title: 'Song A',
      artist: 'Artist One',
      thumbnailUrl: 'https://example.com/a.jpg',
      duration: Duration(minutes: 3),
      trackUrl: 'https://www.youtube.com/watch?v=s1',
    );
    const trackB = Track(
      id: 's2',
      title: 'Song B',
      artist: 'Artist Two',
      thumbnailUrl: '',
      duration: Duration(minutes: 4),
      trackUrl: 'https://www.youtube.com/watch?v=s2',
    );

    await repo.recordPlay(trackA);
    await repo.recordPlay(trackA);
    await repo.recordPlay(trackB);
    await repo.addListenTime(trackA, 90000);
    await repo.addListenTime(trackB, 30000);

    final snap = repo.loadSnapshot();
    expect(snap.totalPlays, 3);
    expect(snap.totalListenMs, 120000);
    expect(snap.uniqueArtistsCount, 2);
    expect(snap.topTracks.first.track.id, 's1');
    expect(snap.topTracks.first.playCount, 2);
    expect(snap.topArtists.first.artistName, 'Artist One');
  });
}
