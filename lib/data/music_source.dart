import 'package:flutter/foundation.dart';
import 'package:spotify_app/models/track.dart';

enum MusicSearchFilter {
  all('All'),
  songs('Songs'),
  artists('Artists'),
  albums('Albums'),
  playlists('Playlists');

  const MusicSearchFilter(this.label);
  final String label;
}

@immutable
class CatalogArtist {
  const CatalogArtist({
    required this.name,
    required this.url,
    required this.thumbnailUrl,
    this.subscriberCount,
    this.isVerified = false,
  });

  final String name;
  final String url;
  final String thumbnailUrl;
  final int? subscriberCount;
  final bool isVerified;
}

@immutable
class CatalogPlaylist {
  const CatalogPlaylist({
    required this.title,
    required this.url,
    required this.artistOrAuthor,
    required this.thumbnailUrl,
    this.trackCount = 0,
    this.isAlbum = false,
  });

  final String title;
  final String url;
  final String artistOrAuthor;
  final String thumbnailUrl;
  final int trackCount;
  final bool isAlbum;
}

@immutable
class SearchPageResult {
  const SearchPageResult({
    this.tracks = const [],
    this.artists = const [],
    this.playlists = const [],
    this.nextPageToken,
  });

  final List<Track> tracks;
  final List<CatalogArtist> artists;
  final List<CatalogPlaylist> playlists;
  final Object? nextPageToken;

  bool get isEmpty => tracks.isEmpty && artists.isEmpty && playlists.isEmpty;
}

@immutable
class PlaylistDetailsResult {
  const PlaylistDetailsResult({
    required this.title,
    required this.author,
    required this.thumbnailUrl,
    required this.tracks,
    required this.url,
  });

  final String title;
  final String author;
  final String thumbnailUrl;
  final List<Track> tracks;
  final String url;
}

@immutable
class ArtistDetailsResult {
  const ArtistDetailsResult({
    required this.name,
    required this.url,
    required this.avatarUrl,
    required this.bannerUrl,
    this.subscriberCount,
    this.isVerified = false,
    this.topTracks = const [],
    this.albums = const [],
  });

  final String name;
  final String url;
  final String avatarUrl;
  final String bannerUrl;
  final int? subscriberCount;
  final bool isVerified;
  final List<Track> topTracks;
  final List<CatalogPlaylist> albums;
}

/// Abstraction over any remote music catalog and stream resolver.
abstract class MusicSource {
  Future<List<Track>> search(String query);
  Future<String> resolveAudioUrl(String trackUrl);
  Future<List<Track>> playlistTracks(String playlistUrl);

  /// Returns ordered candidate playback URLs (highest priority first) so
  /// playback fallback can try alternate streams without re-extracting.
  Future<List<String>> resolveAudioCandidates(String trackUrl) async {
    return [await resolveAudioUrl(trackUrl)];
  }

  /// Optional HTTP headers required when streaming resolved URLs.
  Map<String, String>? get streamHeaders => null;

  Future<SearchPageResult> searchPaged(
    String query, {
    MusicSearchFilter filter = MusicSearchFilter.all,
    Object? pageToken,
  }) async {
    final tracks = await search(query);
    return SearchPageResult(tracks: tracks);
  }

  Future<List<String>> getSuggestions(String query) async => const [];

  Future<PlaylistDetailsResult> fetchPlaylistDetails(String playlistUrl) async {
    final tracks = await playlistTracks(playlistUrl);
    return PlaylistDetailsResult(
      title: 'Playlist',
      author: 'YouTube Music',
      thumbnailUrl: tracks.isNotEmpty ? tracks.first.thumbnailUrl : '',
      tracks: tracks,
      url: playlistUrl,
    );
  }

  Future<ArtistDetailsResult> fetchArtistDetails(String artistUrl) async {
    throw const MusicSourceException('Artist lookup is not supported.');
  }

  /// Returns related/recommended tracks for continuous autoplay ("Song Radio").
  Future<List<Track>> getRelatedTracks(String trackUrl) async => const [];
}

/// User-friendly error thrown by [MusicSource] implementations.
class MusicSourceException implements Exception {
  const MusicSourceException(
    this.message, {
    this.isRateLimited = false,
    this.cause,
  });

  final String message;
  final bool isRateLimited;
  final Object? cause;

  @override
  String toString() => 'MusicSourceException($message)';
}
