import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spotify_app/data/listening_stats_repository.dart';
import 'package:spotify_app/models/track.dart';

final listeningStatsRepositoryProvider =
    Provider<ListeningStatsRepository>((ref) {
  return ListeningStatsRepository();
});

class StatsNotifier extends StateNotifier<ListeningStatsSnapshot> {
  StatsNotifier(this._repo) : super(_repo.loadSnapshot());

  final ListeningStatsRepository _repo;

  Future<void> recordPlay(Track track) async {
    await _repo.recordPlay(track);
    state = _repo.loadSnapshot();
  }

  Future<void> addListenTime(Track track, int deltaMs) async {
    if (deltaMs <= 0) return;
    await _repo.addListenTime(track, deltaMs);
    state = _repo.loadSnapshot();
  }

  Future<void> clear() async {
    await _repo.clear();
    state = const ListeningStatsSnapshot();
  }
}

final listeningStatsProvider =
    StateNotifierProvider<StatsNotifier, ListeningStatsSnapshot>((ref) {
  return StatsNotifier(ref.watch(listeningStatsRepositoryProvider));
});
