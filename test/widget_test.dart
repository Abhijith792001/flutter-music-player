import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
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
    );

    final restored = repo.load();
    expect(restored.track, equals(track));
    expect(restored.position, const Duration(seconds: 74));
    expect(restored.sourceLabel, 'Liked Songs');
    expect(restored.shuffleEnabled, isTrue);
    expect(restored.repeatMode, PlayerRepeatMode.one);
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
}
