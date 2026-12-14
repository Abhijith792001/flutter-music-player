import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spotify_app/data/music_source.dart';
import 'package:spotify_app/data/playlists_repository.dart';
import 'package:spotify_app/data/recents_repository.dart';
import 'package:spotify_app/data/search_history_repository.dart';
import 'package:spotify_app/models/local_playlist.dart';
import 'package:spotify_app/models/track.dart';
import 'package:spotify_app/providers/music_source_provider.dart';

final playlistsRepositoryProvider = Provider<PlaylistsRepository>((ref) {
  return PlaylistsRepository();
});

final recentsRepositoryProvider = Provider<RecentsRepository>((ref) {
  return RecentsRepository();
});

final searchHistoryRepositoryProvider =
    Provider<SearchHistoryRepository>((ref) {
  return SearchHistoryRepository();
});

class PlaylistsNotifier extends StateNotifier<List<LocalPlaylist>> {
  PlaylistsNotifier(this._repo, this._source) : super(_repo.getAll());

  final PlaylistsRepository _repo;
  final MusicSource _source;

  Future<LocalPlaylist> createPlaylist(String name) async {
    final created = await _repo.create(name: name);
    state = _repo.getAll();
    return created;
  }

  Future<void> renamePlaylist(String id, String newName) async {
    await _repo.rename(id, newName);
    state = _repo.getAll();
  }

  Future<void> deletePlaylist(String id) async {
    await _repo.delete(id);
    state = _repo.getAll();
  }

  Future<bool> addTrack(String playlistId, Track track) async {
    final added = await _repo.addTrack(playlistId, track);
    state = _repo.getAll();
    return added;
  }

  Future<void> removeTrack(String playlistId, String trackId) async {
    await _repo.removeTrack(playlistId, trackId);
    state = _repo.getAll();
  }

  /// Imports a public YouTube / YouTube Music playlist URL into a new local playlist.
  Future<LocalPlaylist> importPublicPlaylist(String url) async {
    final details = await _source.fetchPlaylistDetails(url.trim());
    if (details.tracks.isEmpty) {
      throw const MusicSourceException(
          'That playlist appears to be empty or private.');
    }
    final created = await _repo.create(
      name: details.title,
      tracks: details.tracks,
      sourceUrl: details.url,
      coverUrl: details.thumbnailUrl,
    );
    state = _repo.getAll();
    return created;
  }
}

final playlistsProvider =
    StateNotifierProvider<PlaylistsNotifier, List<LocalPlaylist>>((ref) {
  return PlaylistsNotifier(
    ref.watch(playlistsRepositoryProvider),
    ref.watch(musicSourceProvider),
  );
});

class RecentsNotifier extends StateNotifier<List<Track>> {
  RecentsNotifier(this._repo) : super(_repo.getAll());

  final RecentsRepository _repo;

  Future<void> recordPlay(Track track) async {
    await _repo.record(track);
    state = _repo.getAll();
  }

  Future<void> clear() async {
    await _repo.clear();
    state = const [];
  }
}

final recentsProvider =
    StateNotifierProvider<RecentsNotifier, List<Track>>((ref) {
  return RecentsNotifier(ref.watch(recentsRepositoryProvider));
});

class SearchHistoryNotifier extends StateNotifier<List<String>> {
  SearchHistoryNotifier(this._repo) : super(_repo.getAll());

  final SearchHistoryRepository _repo;

  Future<void> addQuery(String query) async {
    await _repo.add(query);
    state = _repo.getAll();
  }

  Future<void> removeQuery(String query) async {
    await _repo.remove(query);
    state = _repo.getAll();
  }

  Future<void> clear() async {
    await _repo.clear();
    state = const [];
  }
}

final searchHistoryProvider =
    StateNotifierProvider<SearchHistoryNotifier, List<String>>((ref) {
  return SearchHistoryNotifier(ref.watch(searchHistoryRepositoryProvider));
});
