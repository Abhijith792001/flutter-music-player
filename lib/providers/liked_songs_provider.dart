import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spotify_app/data/liked_songs_repository.dart';
import 'package:spotify_app/data/session_repository.dart';
import 'package:spotify_app/models/track.dart';

/// Overridden at startup in `main()` with an initialized [SharedPreferences] instance.
final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError('sharedPreferencesProvider must be overridden in main()');
});

final likedSongsRepositoryProvider = Provider<LikedSongsRepository>((ref) {
  return LikedSongsRepository();
});

final sessionRepositoryProvider = Provider<SessionRepository>((ref) {
  return SessionRepository(ref.watch(sharedPreferencesProvider));
});

class LikedSongsNotifier extends StateNotifier<List<Track>> {
  LikedSongsNotifier(this._repo) : super(_repo.getAll());

  final LikedSongsRepository _repo;

  Future<bool> toggleLike(Track track) async {
    final liked = await _repo.toggle(track);
    state = _repo.getAll();
    return liked;
  }

  Future<void> remove(String trackId) async {
    await _repo.remove(trackId);
    state = _repo.getAll();
  }
}

final likedSongsProvider =
    StateNotifierProvider<LikedSongsNotifier, List<Track>>((ref) {
  return LikedSongsNotifier(ref.watch(likedSongsRepositoryProvider));
});

final isTrackLikedProvider = Provider.family<bool, String>((ref, trackId) {
  final likedTracks = ref.watch(likedSongsProvider);
  return likedTracks.any((t) => t.id == trackId);
});
