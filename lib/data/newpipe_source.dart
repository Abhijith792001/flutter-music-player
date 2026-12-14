import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:newpipeextractor_dart/newpipeextractor_dart.dart';
import 'package:spotify_app/data/music_source.dart';
import 'package:spotify_app/models/track.dart';

/// [MusicSource] implementation backed by NewPipe Extractor (YouTube Music).
class NewPipeSource implements MusicSource {
  bool _hasPrintedFirstSearch = false;
  final Map<String, ({int attempt, DateTime at})> _recentResolveAttempts = {};

  @override
  Map<String, String>? get streamHeaders => ExtractorHttpClient.defaultHeaders;

  @override
  Future<List<Track>> search(String query) async {
    final page = await searchPaged(query, filter: MusicSearchFilter.songs);
    return page.tracks;
  }

  @override
  Future<SearchPageResult> searchPaged(
    String query, {
    MusicSearchFilter filter = MusicSearchFilter.all,
    Object? pageToken,
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const SearchPageResult();

    final token = pageToken is PageToken ? pageToken : null;

    return _runGuarded(() async {
      if (filter == MusicSearchFilter.all) {
        if (token != null) {
          final nextSongs = await SearchExtractor.searchMusicNextPage(
            trimmed,
            [SearchFilter.musicSongs.value],
            token,
          );
          return SearchPageResult(
            tracks: _mapVideos(nextSongs.result.videos),
            nextPageToken: nextSongs.next,
          );
        }

        final songsFuture = SearchExtractor.searchYoutubeMusic(
          trimmed,
          [SearchFilter.musicSongs.value],
        );
        final artistsFuture = SearchExtractor.searchYoutubeMusic(
          trimmed,
          [SearchFilter.musicArtists.value],
        ).catchError((_) => (result: const SearchResult(), next: null));
        final albumsFuture = SearchExtractor.searchYoutubeMusic(
          trimmed,
          [SearchFilter.musicAlbums.value],
        ).catchError((_) => (result: const SearchResult(), next: null));

        final results = await Future.wait([
          songsFuture,
          artistsFuture,
          albumsFuture,
        ]);

        final songsPage = results[0];
        final artistsPage = results[1];
        final albumsPage = results[2];

        _logFirstSearch(trimmed, songsPage.result.videos.length);

        return SearchPageResult(
          tracks: _mapVideos(songsPage.result.videos),
          artists: _mapArtists(artistsPage.result.channels).take(3).toList(),
          playlists:
              _mapPlaylists(albumsPage.result.playlists, isAlbum: true)
                  .take(4)
                  .toList(),
          nextPageToken: songsPage.next,
        );
      }

      final npFilter = switch (filter) {
        MusicSearchFilter.songs => SearchFilter.musicSongs.value,
        MusicSearchFilter.artists => SearchFilter.musicArtists.value,
        MusicSearchFilter.albums => SearchFilter.musicAlbums.value,
        MusicSearchFilter.playlists => SearchFilter.musicPlaylists.value,
        MusicSearchFilter.all => SearchFilter.musicSongs.value,
      };

      final page = token != null
          ? await SearchExtractor.searchMusicNextPage(
              trimmed,
              [npFilter],
              token,
            )
          : await SearchExtractor.searchYoutubeMusic(trimmed, [npFilter]);

      if (filter == MusicSearchFilter.songs && token == null) {
        _logFirstSearch(trimmed, page.result.videos.length);
      }

      return SearchPageResult(
        tracks: _mapVideos(page.result.videos),
        artists: _mapArtists(page.result.channels),
        playlists: _mapPlaylists(
          page.result.playlists,
          isAlbum: filter == MusicSearchFilter.albums,
        ),
        nextPageToken: page.next,
      );
    });
  }

  void _logFirstSearch(String query, int count) {
    if (_hasPrintedFirstSearch) return;
    _hasPrintedFirstSearch = true;
    debugPrint(
      '[NewPipeSource] First searchYoutubeMusic("$query") -> '
      'result.videos.length=$count',
    );
  }

  @override
  Future<List<String>> getSuggestions(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const [];
    try {
      return await SearchExtractor.getSearchSuggestions(trimmed);
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<String> resolveAudioUrl(String trackUrl) async {
    final ordered = await resolveAudioCandidates(trackUrl);
    // Advance through candidate streams only when retrying within 20 seconds;
    // otherwise start fresh at the highest-priority stream.
    final now = DateTime.now();
    final prev = _recentResolveAttempts[trackUrl];
    final isQuickRetry =
        prev != null && now.difference(prev.at) < const Duration(seconds: 20);
    final nextIndex = isQuickRetry ? (prev.attempt + 1) % ordered.length : 0;
    _recentResolveAttempts[trackUrl] = (attempt: nextIndex, at: now);
    return ordered[nextIndex];
  }

  @override
  Future<List<String>> resolveAudioCandidates(String trackUrl) async {
    if (trackUrl.trim().isEmpty) {
      throw const MusicSourceException('Track URL is missing.');
    }

    return _runGuarded(() async {
      final video = await VideoExtractor.getStream(trackUrl);
      final streams = List<AudioOnlyStream>.of(video.audioOnlyStreams)
        ..sort((a, b) => b.averageBitrate.compareTo(a.averageBitrate));

      final ordered = <String>[];
      void addCandidate(String? url) {
        if (url != null && url.isNotEmpty && !ordered.contains(url)) {
          ordered.add(url);
        }
      }

      addCandidate(video.audioWithHighestQuality?.url);
      addCandidate(video.audioWithBestAacQuality?.url);
      for (final s in streams) {
        addCandidate(s.url);
      }
      // Muxed MP4 fallback (e.g. itag=18) for tracks where audio-only URLs 403.
      addCandidate(video.videoWithHighestQuality?.url);
      for (final v in video.videoStreams) {
        addCandidate(v.url);
      }

      if (ordered.isEmpty) {
        throw const MusicSourceException(
            'No playable audio stream was found for this track.');
      }

      return ordered;
    });
  }

  @override
  Future<List<Track>> getRelatedTracks(String trackUrl) async {
    if (trackUrl.trim().isEmpty) return const [];
    return _runGuarded(() async {
      final result = await VideoExtractor.getRelatedStreams(trackUrl);
      return _mapVideos(result.videos)
          .where((t) => t.trackUrl != trackUrl)
          .toList(growable: false);
    });
  }

  @override
  Future<List<Track>> playlistTracks(String playlistUrl) async {
    if (playlistUrl.trim().isEmpty) {
      throw const MusicSourceException('Playlist URL is missing.');
    }

    return _runGuarded(() async {
      final tracks = <Track>[];
      var page = await PlaylistExtractor.getPlaylistStreams(playlistUrl);
      tracks.addAll(_mapVideos(page.items));
      var pageGuard = 0;
      while (page.next != null && pageGuard < 10) {
        pageGuard++;
        page =
            await PlaylistExtractor.getPlaylistNextPage(playlistUrl, page.next!);
        tracks.addAll(_mapVideos(page.items));
      }
      return tracks;
    });
  }

  @override
  Future<PlaylistDetailsResult> fetchPlaylistDetails(String playlistUrl) async {
    if (playlistUrl.trim().isEmpty) {
      throw const MusicSourceException('Playlist URL is missing.');
    }

    return _runGuarded(() async {
      final detailsFuture = PlaylistExtractor.getPlaylistDetails(playlistUrl);
      final tracksFuture = playlistTracks(playlistUrl);
      final details = await detailsFuture;
      final tracks = await tracksFuture;

      final cover = _selectHighestResThumbnail(details.thumbnails);
      return PlaylistDetailsResult(
        title: details.name?.trim().isNotEmpty == true
            ? details.name!.trim()
            : 'Playlist',
        author: details.uploaderName?.trim().isNotEmpty == true
            ? details.uploaderName!.trim()
            : 'YouTube Music',
        thumbnailUrl: cover.isNotEmpty
            ? cover
            : (tracks.isNotEmpty ? tracks.first.thumbnailUrl : ''),
        tracks: tracks,
        url: playlistUrl,
      );
    });
  }

  @override
  Future<ArtistDetailsResult> fetchArtistDetails(String artistUrl) async {
    if (artistUrl.trim().isEmpty) {
      throw const MusicSourceException('Artist URL is missing.');
    }

    return _runGuarded(() async {
      final info = await ChannelExtractor.getChannelInfo(artistUrl);
      final uploadsFuture = ChannelExtractor.getChannelUploads(artistUrl)
          .catchError((_) => (items: <StreamInfoItem>[], next: null));

      Future<List<CatalogPlaylist>> albumsFuture = Future.value(const []);
      if (info.tabs.contains(ChannelTab.albums)) {
        albumsFuture = ChannelExtractor.getChannelTabContent(artistUrl, 'albums')
            .then((tab) => _mapPlaylists(tab.playlists, isAlbum: true))
            .catchError((_) => const <CatalogPlaylist>[]);
      } else if (info.tabs.contains(ChannelTab.playlists)) {
        albumsFuture =
            ChannelExtractor.getChannelTabContent(artistUrl, 'playlists')
                .then((tab) => _mapPlaylists(tab.playlists))
                .catchError((_) => const <CatalogPlaylist>[]);
      }

      final uploads = await uploadsFuture;
      final albums = await albumsFuture;

      return ArtistDetailsResult(
        name: info.name?.trim().isNotEmpty == true
            ? info.name!.trim()
            : 'Artist',
        url: info.url ?? artistUrl,
        avatarUrl: _selectHighestResThumbnail(info.avatars),
        bannerUrl: _selectHighestResThumbnail(info.banners),
        subscriberCount: info.subscriberCount,
        isVerified: info.isVerified,
        topTracks: _mapVideos(uploads.items),
        albums: albums,
      );
    });
  }

  List<Track> _mapVideos(List<StreamInfoItem> items) {
    return items
        .where((item) => (item.url ?? '').isNotEmpty)
        .map(_mapStreamInfoItem)
        .toList(growable: false);
  }

  List<CatalogArtist> _mapArtists(List<ChannelInfoItem> items) {
    return items
        .where((item) => (item.url ?? '').isNotEmpty)
        .map(
          (item) => CatalogArtist(
            name: item.name?.trim().isNotEmpty == true
                ? item.name!.trim()
                : 'Artist',
            url: item.url!,
            thumbnailUrl: _selectHighestResThumbnail(item.thumbnails),
            subscriberCount: item.subscriberCount,
            isVerified: item.isVerified,
          ),
        )
        .toList(growable: false);
  }

  List<CatalogPlaylist> _mapPlaylists(
    List<PlaylistInfoItem> items, {
    bool isAlbum = false,
  }) {
    return items
        .where((item) => (item.url ?? '').isNotEmpty)
        .map(
          (item) => CatalogPlaylist(
            title: item.name?.trim().isNotEmpty == true
                ? item.name!.trim()
                : 'Playlist',
            url: item.url!,
            artistOrAuthor: item.uploaderName?.trim().isNotEmpty == true
                ? item.uploaderName!.trim()
                : 'YouTube Music',
            thumbnailUrl: _selectHighestResThumbnail(item.thumbnails),
            trackCount: item.streamCount,
            isAlbum: isAlbum,
          ),
        )
        .toList(growable: false);
  }

  Track _mapStreamInfoItem(StreamInfoItem item) {
    final url = item.url ?? '';
    final id = (item.id != null && item.id!.isNotEmpty) ? item.id! : url;
    final thumb = _selectHighestResThumbnail(item.thumbnails);
    return Track(
      id: id,
      title: item.name?.trim().isNotEmpty == true
          ? item.name!.trim()
          : 'Unknown Title',
      artist: item.uploaderName?.trim().isNotEmpty == true
          ? item.uploaderName!.trim()
          : 'Unknown Artist',
      thumbnailUrl: thumb,
      duration: Duration(seconds: item.duration ?? 0),
      trackUrl: url,
    );
  }

  /// Picks the largest available thumbnail and upgrades low-res Google/YT
  /// image size parameters so full-screen player artwork stays crisp.
  String _selectHighestResThumbnail(List<String> thumbnails) {
    if (thumbnails.isEmpty) return '';
    String best = thumbnails.last;
    int bestWidth = -1;
    final widthRegex = RegExp(r'[=w](\d+)');
    for (final url in thumbnails) {
      final match = widthRegex.firstMatch(url);
      final width = int.tryParse(match?.group(1) ?? '') ?? 0;
      if (width >= bestWidth) {
        bestWidth = width;
        best = url;
      }
    }
    return _upgradeThumbnailResolution(best);
  }

  String _upgradeThumbnailResolution(String url) {
    if (url.isEmpty) return url;
    if (url.contains('googleusercontent.com') || url.contains('ggpht.com')) {
      final upgradedWh = url.replaceAllMapped(
        RegExp(r'=w\d+-h\d+'),
        (_) => '=w720-h720',
      );
      if (upgradedWh != url) return upgradedWh;
      return url.replaceAllMapped(RegExp(r'=s\d+'), (_) => '=s720');
    }
    if (url.contains('i.ytimg.com/vi/')) {
      return url
          .replaceFirst('/default.jpg', '/hqdefault.jpg')
          .replaceFirst('/mqdefault.jpg', '/hqdefault.jpg');
    }
    return url;
  }

  Future<T> _runGuarded<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on MusicSourceException {
      rethrow;
    } on ExtractorException catch (e) {
      throw _mapExtractorException(e);
    } on PlatformException catch (e) {
      throw MusicSourceException(
        e.message?.isNotEmpty == true
            ? e.message!
            : 'Failed to reach music service (${e.code}).',
        cause: e,
      );
    } catch (e) {
      throw MusicSourceException(
        'Something went wrong while loading music. Please try again.',
        cause: e,
      );
    }
  }

  MusicSourceException _mapExtractorException(ExtractorException e) {
    return switch (e) {
      BadUrlException() =>
        MusicSourceException('Invalid track or playlist link.', cause: e),
      StreamIsNullException() =>
        MusicSourceException('Audio stream is unavailable.', cause: e),
      RequestLimitExceededException() => MusicSourceException(
          'Rate limited right now. Please wait a moment and retry.',
          isRateLimited: true,
          cause: e,
        ),
      TransientFailureException() => MusicSourceException(
          'Temporary server error. Please retry.',
          cause: e,
        ),
      FatalFailureException() => MusicSourceException(
          'Could not load this music item.',
          cause: e,
        ),
      ReCaptchaRequiredException() => MusicSourceException(
          'Verification required. Please complete the check and retry.',
          cause: e,
        ),
    };
  }
}
