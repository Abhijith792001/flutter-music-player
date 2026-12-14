import 'dart:async';
import 'dart:math';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:palette_generator/palette_generator.dart';
import 'package:spotify_app/data/app_audio_handler.dart';
import 'package:spotify_app/data/downloads_repository.dart';
import 'package:spotify_app/data/music_source.dart';
import 'package:spotify_app/data/session_repository.dart';
import 'package:spotify_app/models/track.dart';
import 'package:spotify_app/providers/downloads_provider.dart';
import 'package:spotify_app/providers/library_provider.dart';
import 'package:spotify_app/providers/liked_songs_provider.dart';
import 'package:spotify_app/providers/music_source_provider.dart';
import 'package:spotify_app/providers/stats_provider.dart';

@immutable
class AppPlayerState {
  const AppPlayerState({
    this.queue = const [],
    this.currentIndex = -1,
    this.isPlaying = false,
    this.isLoading = false,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.shuffleEnabled = false,
    this.repeatMode = PlayerRepeatMode.off,
    this.autoplayEnabled = true,
    this.sourceLabel = 'Search',
    this.dominantColor,
    this.errorMessage,
    this.sleepTimerRemaining,
    this.sleepTimerEndOfTrack = false,
  });

  final List<Track> queue;
  final int currentIndex;
  final bool isPlaying;
  final bool isLoading;
  final Duration position;
  final Duration duration;
  final bool shuffleEnabled;
  final PlayerRepeatMode repeatMode;
  final bool autoplayEnabled;
  final String sourceLabel;
  final Color? dominantColor;
  final String? errorMessage;
  final Duration? sleepTimerRemaining;
  final bool sleepTimerEndOfTrack;

  bool get hasSleepTimer =>
      sleepTimerRemaining != null || sleepTimerEndOfTrack;

  Track? get currentTrack =>
      (currentIndex >= 0 && currentIndex < queue.length)
          ? queue[currentIndex]
          : null;

  List<Track> get upcomingQueue =>
      (currentIndex >= 0 && currentIndex + 1 < queue.length)
          ? queue.sublist(currentIndex + 1)
          : const [];

  bool get hasNext =>
      currentIndex >= 0 &&
      (currentIndex + 1 < queue.length ||
          (repeatMode == PlayerRepeatMode.all && queue.isNotEmpty) ||
          autoplayEnabled);

  bool get hasPrevious =>
      currentIndex >= 0 &&
      (position.inSeconds > 3 ||
          currentIndex > 0 ||
          (repeatMode == PlayerRepeatMode.all && queue.isNotEmpty));

  double get progress {
    final totalMs = duration.inMilliseconds;
    if (totalMs <= 0) return 0;
    return (position.inMilliseconds / totalMs).clamp(0.0, 1.0);
  }

  Duration get remaining {
    final rem = duration - position;
    return rem.isNegative ? Duration.zero : rem;
  }

  AppPlayerState copyWith({
    List<Track>? queue,
    int? currentIndex,
    bool? isPlaying,
    bool? isLoading,
    Duration? position,
    Duration? duration,
    bool? shuffleEnabled,
    PlayerRepeatMode? repeatMode,
    bool? autoplayEnabled,
    String? sourceLabel,
    Color? dominantColor,
    bool clearDominantColor = false,
    String? errorMessage,
    bool clearError = false,
    Duration? sleepTimerRemaining,
    bool? sleepTimerEndOfTrack,
    bool clearSleepTimer = false,
  }) {
    return AppPlayerState(
      queue: queue ?? this.queue,
      currentIndex: currentIndex ?? this.currentIndex,
      isPlaying: isPlaying ?? this.isPlaying,
      isLoading: isLoading ?? this.isLoading,
      position: position ?? this.position,
      duration: duration ?? this.duration,
      shuffleEnabled: shuffleEnabled ?? this.shuffleEnabled,
      repeatMode: repeatMode ?? this.repeatMode,
      autoplayEnabled: autoplayEnabled ?? this.autoplayEnabled,
      sourceLabel: sourceLabel ?? this.sourceLabel,
      dominantColor:
          clearDominantColor ? null : (dominantColor ?? this.dominantColor),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      sleepTimerRemaining: clearSleepTimer
          ? null
          : (sleepTimerRemaining ?? this.sleepTimerRemaining),
      sleepTimerEndOfTrack: clearSleepTimer
          ? false
          : (sleepTimerEndOfTrack ?? this.sleepTimerEndOfTrack),
    );
  }
}

class _CachedStreamUrls {
  const _CachedStreamUrls(this.urls, this.fetchedAt);
  final List<String> urls;
  final DateTime fetchedAt;

  bool get isFresh =>
      urls.isNotEmpty &&
      DateTime.now().difference(fetchedAt) < const Duration(hours: 2);
}

final audioHandlerProvider = Provider<AppAudioHandler>((ref) {
  throw UnimplementedError('audioHandlerProvider must be overridden in main()');
});

class PlayerNotifier extends StateNotifier<AppPlayerState> {
  PlayerNotifier(
    this._source,
    this._sessionRepo,
    this._handler, {
    DownloadsRepository? downloadsRepo,
    void Function(Track track)? onTrackPlayed,
    void Function(Track track, int deltaMs)? onListenProgress,
  })  : _downloadsRepo = downloadsRepo,
        _onTrackPlayed = onTrackPlayed,
        _onListenProgress = onListenProgress,
        super(const AppPlayerState()) {
    _handler.onPlayRequested = _resumeOrPlay;
    _handler.onPauseRequested = _pauseOnly;
    _handler.onSkipToNextRequested = next;
    _handler.onSkipToPreviousRequested = previous;
    _handler.onSeekRequested = seek;
    _bindPlayerStreams();
    _restoreSession();
  }

  static const int _maxStreamCacheEntries = 60;
  static const int _maxConcurrentPreResolves = 1;
  static const int _maxPlaybackCandidates = 4;
  static const Duration _resolveTimeout = Duration(seconds: 15);
  static const Duration _loadTimeout = Duration(seconds: 10);

  final MusicSource _source;
  final SessionRepository _sessionRepo;
  final AppAudioHandler _handler;
  final DownloadsRepository? _downloadsRepo;
  final void Function(Track track)? _onTrackPlayed;
  final void Function(Track track, int deltaMs)? _onListenProgress;
  AudioPlayer get _player => _handler.player;
  final List<StreamSubscription<dynamic>> _subscriptions = [];
  final Map<String, Color> _colorCache = {};
  final Map<String, _CachedStreamUrls> _streamCache = {};
  final Map<String, Future<List<String>>> _inFlightResolves = {};
  final Map<String, List<Track>> _relatedCache = {};
  final Map<String, Future<List<Track>>> _inFlightRelated = {};
  int _activePreResolves = 0;
  final Random _random = Random();

  List<Track> _unshuffledQueue = [];
  int _playRequestToken = 0;
  bool _isTransitioning = false;
  bool _needsInitialLoad = false;
  DateTime _lastPositionPersist = DateTime.fromMillisecondsSinceEpoch(0);
  Timer? _sleepTimer;
  Timer? _preResolveDelayTimer;
  int _sleepTimerGeneration = 0;
  Duration _lastListenPosition = Duration.zero;
  int _pendingListenMs = 0;
  Track? _pendingListenTrack;

  void _restoreSession() {
    final saved = _sessionRepo.load();
    if (saved.track == null) {
      state = state.copyWith(
        shuffleEnabled: saved.shuffleEnabled,
        repeatMode: saved.repeatMode,
        autoplayEnabled: saved.autoplayEnabled,
      );
      return;
    }

    final track = saved.track!;
    _unshuffledQueue = [track];
    _needsInitialLoad = true;
    state = state.copyWith(
      queue: [track],
      currentIndex: 0,
      position: saved.position,
      duration: track.duration,
      sourceLabel: saved.sourceLabel,
      shuffleEnabled: saved.shuffleEnabled,
      repeatMode: saved.repeatMode,
      autoplayEnabled: saved.autoplayEnabled,
      isPlaying: false,
      isLoading: false,
    );
    unawaited(_loadDominantColor(track));
    unawaited(_preResolveTrack(track));
  }

  void _bindPlayerStreams() {
    _subscriptions.add(
      _player.playingStream.listen((playing) {
        state = state.copyWith(isPlaying: playing);
        if (!playing && !_needsInitialLoad && state.currentTrack != null) {
          _flushListenProgress();
          unawaited(_sessionRepo.savePosition(state.position));
        }
      }),
    );

    _subscriptions.add(
      _player.processingStateStream.listen((processing) {
        final busy = processing == ProcessingState.loading ||
            processing == ProcessingState.buffering;
        if (!_isTransitioning) {
          state = state.copyWith(isLoading: busy);
        }
        if (processing == ProcessingState.completed && !_isTransitioning) {
          unawaited(_handleTrackCompleted());
        }
      }),
    );

    _subscriptions.add(
      _player.positionStream.listen((pos) {
        if (_needsInitialLoad) return;
        state = state.copyWith(position: pos);
        final currentTrack = state.currentTrack;
        if (_player.playing && currentTrack != null) {
          if (state.autoplayEnabled &&
              _computeNextIndex() == null &&
              state.duration > Duration.zero &&
              (state.duration - pos) <= const Duration(seconds: 25) &&
              !_relatedCache.containsKey(currentTrack.id) &&
              !_inFlightRelated.containsKey(currentTrack.id)) {
            unawaited(_prefetchAutoplay(currentTrack));
          }
          if (_pendingListenTrack?.id != currentTrack.id) {
            _flushListenProgress();
            _pendingListenTrack = currentTrack;
            _lastListenPosition = pos;
          } else {
            final deltaMs =
                pos.inMilliseconds - _lastListenPosition.inMilliseconds;
            _lastListenPosition = pos;
            if (deltaMs > 0 && deltaMs <= 5000) {
              _pendingListenMs += deltaMs;
              if (_pendingListenMs >= 10000) {
                _flushListenProgress();
              }
            }
          }
        }
        final now = DateTime.now();
        if (now.difference(_lastPositionPersist) >= const Duration(seconds: 5) &&
            currentTrack != null) {
          _lastPositionPersist = now;
          unawaited(_sessionRepo.savePosition(pos));
        }
      }),
    );

    _subscriptions.add(
      _player.durationStream.listen((dur) {
        if (dur != null && dur > Duration.zero) {
          state = state.copyWith(duration: dur);
        }
      }),
    );
  }

  Future<void> _handleTrackCompleted() async {
    final track = state.currentTrack;
    if (track == null) return;
    _flushListenProgress();

    if (state.sleepTimerEndOfTrack) {
      cancelSleepTimer();
      await _player.pause();
      await _player.seek(Duration.zero);
      state = state.copyWith(position: Duration.zero);
      unawaited(_sessionRepo.savePosition(Duration.zero));
      return;
    }

    if (state.repeatMode == PlayerRepeatMode.one) {
      await _player.seek(Duration.zero);
      unawaited(_player.play());
      return;
    }

    final nextIdx = _computeNextIndex();
    if (nextIdx != null) {
      await _playQueueIndex(nextIdx);
    } else if (state.autoplayEnabled) {
      await _startAutoplayFrom(track);
    } else {
      await _player.pause();
      await _player.seek(Duration.zero);
      state = state.copyWith(position: Duration.zero);
      unawaited(_sessionRepo.savePosition(Duration.zero));
    }
  }

  /// Plays a single track as a 1-item queue.
  Future<void> playTrack(Track track, {String sourceLabel = 'Search'}) {
    return playFromList([track], 0, sourceLabel: sourceLabel);
  }

  /// Creates a queue from [tracks] starting at [startIndex] and begins playback.
  Future<void> playFromList(
    List<Track> tracks,
    int startIndex, {
    String sourceLabel = 'Search',
  }) async {
    if (tracks.isEmpty) return;
    final safeIndex = startIndex.clamp(0, tracks.length - 1);
    _unshuffledQueue = List<Track>.of(tracks);

    List<Track> activeQueue;
    int activeIndex;
    if (state.shuffleEnabled && tracks.length > 1) {
      final selected = tracks[safeIndex];
      final rest = <Track>[
        for (var i = 0; i < tracks.length; i++)
          if (i != safeIndex) tracks[i],
      ]..shuffle(_random);
      activeQueue = [selected, ...rest];
      activeIndex = 0;
    } else {
      activeQueue = List<Track>.of(tracks);
      activeIndex = safeIndex;
    }

    state = state.copyWith(
      queue: activeQueue,
      currentIndex: activeIndex,
      sourceLabel: sourceLabel,
      clearError: true,
    );

    await _playQueueIndex(activeIndex);
  }

  Future<void> jumpToQueueIndex(int queueIndex) async {
    if (queueIndex < 0 || queueIndex >= state.queue.length) return;
    await _playQueueIndex(queueIndex);
  }

  Future<void> next() async {
    final nextIdx = _computeNextIndex();
    if (nextIdx != null) {
      await _playQueueIndex(nextIdx);
      return;
    }
    final current = state.currentTrack;
    if (state.autoplayEnabled && current != null) {
      await _startAutoplayFrom(current);
    }
  }

  /// Inserts [track] immediately after the current track and warms its stream.
  Future<void> playNext(Track track) async {
    if (state.queue.isEmpty || state.currentIndex < 0) {
      await playTrack(track);
      return;
    }
    final insertAt = state.currentIndex + 1;
    final updated = List<Track>.of(state.queue)..insert(insertAt, track);
    final current = state.currentTrack;
    final unshuffled = List<Track>.of(_unshuffledQueue);
    final curUnshuffledIdx =
        current != null ? unshuffled.indexWhere((t) => t.id == current.id) : -1;
    if (curUnshuffledIdx >= 0) {
      unshuffled.insert(curUnshuffledIdx + 1, track);
    } else {
      unshuffled.add(track);
    }
    _unshuffledQueue = unshuffled;
    state = state.copyWith(queue: updated);
    unawaited(_preResolveTrack(track));
  }

  /// Appends [track] to the end of the active queue.
  Future<void> addToQueue(Track track) async {
    if (state.queue.isEmpty || state.currentIndex < 0) {
      await playTrack(track);
      return;
    }
    final updated = List<Track>.of(state.queue)..add(track);
    _unshuffledQueue = List<Track>.of(_unshuffledQueue)..add(track);
    state = state.copyWith(queue: updated);
    unawaited(_preResolveNext());
  }

  void toggleAutoplay() {
    final nextAutoplay = !state.autoplayEnabled;
    state = state.copyWith(autoplayEnabled: nextAutoplay);
    unawaited(
      _sessionRepo.saveModes(
        shuffleEnabled: state.shuffleEnabled,
        repeatMode: state.repeatMode,
        autoplayEnabled: nextAutoplay,
      ),
    );
    if (nextAutoplay) {
      unawaited(_preResolveNext());
    }
  }

  Future<void> previous() async {
    if (state.currentTrack == null) return;
    if (state.position.inSeconds > 3) {
      await seek(Duration.zero);
      return;
    }
    final prevIdx = _computePreviousIndex();
    if (prevIdx != null) {
      await _playQueueIndex(prevIdx);
    } else {
      await seek(Duration.zero);
    }
  }

  int? _computeNextIndex() {
    if (state.queue.isEmpty || state.currentIndex < 0) return null;
    if (state.currentIndex + 1 < state.queue.length) {
      return state.currentIndex + 1;
    }
    if (state.repeatMode == PlayerRepeatMode.all) {
      return 0;
    }
    return null;
  }

  int? _computePreviousIndex() {
    if (state.queue.isEmpty || state.currentIndex < 0) return null;
    if (state.currentIndex > 0) {
      return state.currentIndex - 1;
    }
    if (state.repeatMode == PlayerRepeatMode.all) {
      return state.queue.length - 1;
    }
    return null;
  }

  Future<void> _playQueueIndex(
    int index, {
    Duration initialPosition = Duration.zero,
  }) async {
    if (index < 0 || index >= state.queue.length) return;
    _preResolveDelayTimer?.cancel();
    _flushListenProgress();
    final track = state.queue[index];
    final token = ++_playRequestToken;
    _needsInitialLoad = false;
    _isTransitioning = true;
    _pendingListenTrack = track;
    _lastListenPosition = initialPosition;

    state = state.copyWith(
      currentIndex: index,
      isLoading: true,
      position: initialPosition,
      duration: track.duration,
      dominantColor: _colorCache[track.id],
      clearDominantColor: !_colorCache.containsKey(track.id),
      clearError: true,
    );

    _handler.setNowPlaying(track);
    _handler.setResolving(true);
    unawaited(_loadDominantColor(track));
    _onTrackPlayed?.call(track);
    unawaited(
      _sessionRepo.saveTrackAndPosition(
        track: track,
        position: initialPosition,
        sourceLabel: state.sourceLabel,
      ),
    );

    try {
      await _loadAndPlayWithRetry(
        track,
        token,
        initialPosition: initialPosition,
      );
      if (token == _playRequestToken) {
        _isTransitioning = false;
        _handler.setResolving(false);
        state = state.copyWith(isLoading: false);
        _schedulePreResolveNext(token);
      }
    } on TimeoutException {
      if (token != _playRequestToken) return;
      _isTransitioning = false;
      _handler.setResolving(false);
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Connection timed out while loading "${track.title}".',
      );
    } on MusicSourceException catch (e) {
      if (token != _playRequestToken) return;
      _isTransitioning = false;
      _handler.setResolving(false);
      state = state.copyWith(isLoading: false, errorMessage: e.message);
    } on PlayerException catch (e) {
      if (token != _playRequestToken) return;
      _isTransitioning = false;
      _handler.setResolving(false);
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.message ?? 'Playback failed. Please try again.',
      );
    } catch (_) {
      if (token != _playRequestToken) return;
      _isTransitioning = false;
      _handler.setResolving(false);
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Could not play "${track.title}". Please try again.',
      );
    }
  }

  Future<void> _loadAndPlayWithRetry(
    Track track,
    int token, {
    Duration initialPosition = Duration.zero,
  }) async {
    final localPath = _downloadsRepo?.getLocalFilePath(track.id);
    if (localPath != null) {
      try {
        await _player.setAudioSource(
          AudioSource.file(localPath),
          initialPosition:
              initialPosition > Duration.zero ? initialPosition : Duration.zero,
        );
        _handler.setResolving(false);
        unawaited(_player.play());
        return;
      } on PlayerException catch (e) {
        debugPrint(
          '[PlayerNotifier] Offline file playback failed (${e.message}), falling back to stream...',
        );
      }
    }

    final candidates = await _getOrResolveCandidates(track);
    if (token != _playRequestToken) return;

    final played = await _tryPlayCandidates(
      track,
      token,
      candidates,
      initialPosition: initialPosition,
    );
    if (played || token != _playRequestToken) return;

    // All cached candidates failed (e.g. expired URL); invalidate only this track.
    _streamCache.remove(track.id);
    debugPrint(
      '[PlayerNotifier] All cached streams failed for "${track.title}", re-resolving...',
    );
    final freshCandidates = await _getOrResolveCandidates(track);
    if (token != _playRequestToken) return;

    await _setSourceAndPlay(
      track,
      freshCandidates.first,
      initialPosition: initialPosition,
    );
  }

  Future<bool> _tryPlayCandidates(
    Track track,
    int token,
    List<String> candidates, {
    required Duration initialPosition,
  }) async {
    Object? lastError;
    final defaultHeaders = _source.streamHeaders;
    final limit = candidates.length < _maxPlaybackCandidates
        ? candidates.length
        : _maxPlaybackCandidates;

    for (var i = 0; i < limit; i++) {
      if (token != _playRequestToken) return false;
      final url = candidates[i];
      // Try native ExoPlayer headers first (faster & avoids UA mismatch),
      // then fall back to extractor headers on the primary stream.
      try {
        await _setSourceAndPlay(
          track,
          url,
          initialPosition: initialPosition,
        );
        return true;
      } on PlayerException catch (e) {
        lastError = e;
        if (token != _playRequestToken) return false;
        debugPrint(
          '[PlayerNotifier] Stream candidate $i failed (${e.message}, code=${e.code})',
        );
      } on TimeoutException catch (e) {
        lastError = e;
        if (token != _playRequestToken) return false;
        debugPrint('[PlayerNotifier] Stream candidate $i timed out');
        unawaited(_player.stop());
      }

      if (i == 0 && defaultHeaders != null) {
        try {
          await _setSourceAndPlay(
            track,
            url,
            headers: defaultHeaders,
            initialPosition: initialPosition,
          );
          return true;
        } on PlayerException catch (eHdr) {
          lastError = eHdr;
          if (token != _playRequestToken) return false;
        } on TimeoutException catch (eHdr) {
          lastError = eHdr;
          if (token != _playRequestToken) return false;
          unawaited(_player.stop());
        }
      }
    }

    if (lastError != null) {
      debugPrint(
        '[PlayerNotifier] Exhausted $limit stream candidates ($lastError)',
      );
    }
    return false;
  }

  Future<List<String>> _getOrResolveCandidates(Track track) {
    final cached = _streamCache[track.id];
    if (cached != null && cached.isFresh) {
      return Future.value(cached.urls);
    }
    final existing = _inFlightResolves[track.id];
    if (existing != null) return existing;

    final future = _resolveAndCache(track);
    _inFlightResolves[track.id] = future;
    return future;
  }

  Future<List<String>> _resolveAndCache(Track track) async {
    try {
      final urls = await _source
          .resolveAudioCandidates(track.trackUrl)
          .timeout(_resolveTimeout);
      if (urls.isNotEmpty) {
        if (_streamCache.length >= _maxStreamCacheEntries) {
          _streamCache.remove(_streamCache.keys.first);
        }
        _streamCache[track.id] = _CachedStreamUrls(urls, DateTime.now());
      }
      return urls;
    } finally {
      _inFlightResolves.remove(track.id);
    }
  }

  /// Warms up stream URL resolution for [track] (e.g. on pointer down) so
  /// tapping it starts playback immediately without duplicate extraction.
  void preResolveTrack(Track track) {
    if (_isTransitioning) return;
    unawaited(_preResolveTrack(track));
  }

  Future<void> _preResolveTrack(Track track) async {
    if (track.trackUrl.trim().isEmpty) return;
    if (_downloadsRepo?.isDownloaded(track.id) ?? false) return;
    final existing = _streamCache[track.id];
    if (existing != null && existing.isFresh) return;
    if (_inFlightResolves.containsKey(track.id)) return;
    if (_activePreResolves >= _maxConcurrentPreResolves) return;

    _activePreResolves++;
    try {
      await _getOrResolveCandidates(track);
    } catch (_) {
      // Pre-resolution failures are silent; real playback handles retries/errors.
    } finally {
      _activePreResolves--;
    }
  }

  void _schedulePreResolveNext(int token) {
    _preResolveDelayTimer?.cancel();
    _preResolveDelayTimer = Timer(const Duration(seconds: 2), () {
      if (token != _playRequestToken || _isTransitioning) return;
      unawaited(_preResolveNext());
    });
  }

  Future<void> _preResolveNext() async {
    if (_isTransitioning) return;
    final nextIdx = _computeNextIndex();
    if (nextIdx == null) return;
    await _preResolveTrack(state.queue[nextIdx]);
  }

  Future<List<Track>> _getOrFetchRelated(Track seed) {
    final cached = _relatedCache[seed.id];
    if (cached != null) return Future.value(cached);
    final inFlight = _inFlightRelated[seed.id];
    if (inFlight != null) return inFlight;

    final future = () async {
      try {
        final tracks = await _source.getRelatedTracks(seed.trackUrl);
        if (tracks.isNotEmpty) {
          _relatedCache[seed.id] = tracks;
        }
        return tracks;
      } finally {
        _inFlightRelated.remove(seed.id);
      }
    }();
    _inFlightRelated[seed.id] = future;
    return future;
  }

  List<Track> _pickAutoplayTracks(Track seed, List<Track> candidates) {
    final seenIds = state.queue.map((t) => t.id).toSet();
    var filtered = candidates
        .where((t) => t.id.isNotEmpty && !seenIds.contains(t.id))
        .toList();
    if (filtered.isEmpty) {
      filtered = candidates
          .where((t) => t.id.isNotEmpty && t.id != seed.id)
          .toList();
    }
    return filtered.take(12).toList(growable: false);
  }

  Future<void> _prefetchAutoplay(Track seed) async {
    if (seed.trackUrl.trim().isEmpty) return;
    try {
      final related = await _getOrFetchRelated(seed);
      final picks = _pickAutoplayTracks(seed, related);
      if (picks.isNotEmpty) {
        await _preResolveTrack(picks.first);
      }
    } catch (_) {
      // Silent prefetch; playback handles fallback cleanly.
    }
  }

  Future<void> _startAutoplayFrom(Track seed) async {
    final token = ++_playRequestToken;
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final related = await _getOrFetchRelated(seed);
      if (token != _playRequestToken) return;
      final picks = _pickAutoplayTracks(seed, related);
      if (picks.isEmpty) {
        await _player.pause();
        await _player.seek(Duration.zero);
        state = state.copyWith(isLoading: false, position: Duration.zero);
        unawaited(_sessionRepo.savePosition(Duration.zero));
        return;
      }

      final nextIndex = state.queue.length;
      final updatedQueue = [...state.queue, ...picks];
      _unshuffledQueue = [..._unshuffledQueue, ...picks];
      state = state.copyWith(
        queue: updatedQueue,
        sourceLabel: 'Song Radio',
      );
      await _playQueueIndex(nextIndex);
    } catch (_) {
      if (token != _playRequestToken) return;
      await _player.pause();
      await _player.seek(Duration.zero);
      state = state.copyWith(
        isLoading: false,
        position: Duration.zero,
      );
      unawaited(_sessionRepo.savePosition(Duration.zero));
    }
  }

  Future<void> _setSourceAndPlay(
    Track track,
    String streamUrl, {
    Map<String, String>? headers,
    Duration initialPosition = Duration.zero,
  }) async {
    final source = AudioSource.uri(
      Uri.parse(streamUrl),
      headers: headers,
    );

    await _player
        .setAudioSource(
          source,
          initialPosition:
              initialPosition > Duration.zero ? initialPosition : Duration.zero,
        )
        .timeout(_loadTimeout);
    _handler.setResolving(false);
    // just_audio's play() Future completes only when playback stops/pauses,
    // so do not await it here or loading state & pre-resolve stay blocked.
    unawaited(_player.play());
  }

  Future<void> _loadDominantColor(Track track) async {
    final cached = _colorCache[track.id];
    if (cached != null) {
      if (state.currentTrack?.id == track.id) {
        state = state.copyWith(dominantColor: cached);
      }
      return;
    }
    if (track.thumbnailUrl.isEmpty) return;

    try {
      final palette = await PaletteGenerator.fromImageProvider(
        CachedNetworkImageProvider(track.thumbnailUrl),
        maximumColorCount: 16,
      );
      final raw = palette.vibrantColor?.color ??
          palette.darkVibrantColor?.color ??
          palette.dominantColor?.color ??
          palette.mutedColor?.color;
      if (raw == null) return;

      final hsl = HSLColor.fromColor(raw);
      final darkened = hsl
          .withLightness(hsl.lightness.clamp(0.18, 0.34))
          .withSaturation((hsl.saturation * 0.95).clamp(0.15, 0.85))
          .toColor();
      _colorCache[track.id] = darkened;

      if (state.currentTrack?.id == track.id) {
        state = state.copyWith(dominantColor: darkened);
      }
    } catch (_) {
      // Visual enhancement only.
    }
  }

  Future<void> togglePlayPause() async {
    final track = state.currentTrack;
    if (track == null) return;

    if (_player.playing) {
      await _pauseOnly();
    } else {
      await _resumeOrPlay();
    }
  }

  Future<void> _resumeOrPlay() async {
    final track = state.currentTrack;
    if (track == null) return;
    if (_needsInitialLoad) {
      await _playQueueIndex(
        state.currentIndex,
        initialPosition: state.position,
      );
      return;
    }
    unawaited(_player.play());
  }

  Future<void> _pauseOnly() async {
    if (_player.playing) {
      await _player.pause();
      unawaited(_sessionRepo.savePosition(state.position));
    }
  }

  Future<void> seek(Duration position) async {
    final clamped = position < Duration.zero
        ? Duration.zero
        : (state.duration > Duration.zero && position > state.duration
            ? state.duration
            : position);
    state = state.copyWith(position: clamped);
    if (!_needsInitialLoad) {
      await _player.seek(clamped);
    }
    unawaited(_sessionRepo.savePosition(clamped));
  }

  void toggleShuffle() {
    final nextShuffle = !state.shuffleEnabled;
    final current = state.currentTrack;

    if (state.queue.length <= 1 || current == null) {
      state = state.copyWith(shuffleEnabled: nextShuffle);
      unawaited(
        _sessionRepo.saveModes(
          shuffleEnabled: nextShuffle,
          repeatMode: state.repeatMode,
        ),
      );
      return;
    }

    if (nextShuffle) {
      _unshuffledQueue = List<Track>.of(state.queue);
      final others = <Track>[
        for (var i = 0; i < state.queue.length; i++)
          if (i != state.currentIndex) state.queue[i],
      ]..shuffle(_random);
      state = state.copyWith(
        shuffleEnabled: true,
        queue: [current, ...others],
        currentIndex: 0,
      );
    } else {
      final restored = _unshuffledQueue.isNotEmpty
          ? List<Track>.of(_unshuffledQueue)
          : List<Track>.of(state.queue);
      final idx = restored.indexWhere((t) => t.id == current.id);
      state = state.copyWith(
        shuffleEnabled: false,
        queue: restored,
        currentIndex: idx >= 0 ? idx : 0,
      );
    }

    unawaited(
      _sessionRepo.saveModes(
        shuffleEnabled: nextShuffle,
        repeatMode: state.repeatMode,
      ),
    );
    unawaited(_preResolveNext());
  }

  void cycleRepeatMode() {
    final nextMode = switch (state.repeatMode) {
      PlayerRepeatMode.off => PlayerRepeatMode.all,
      PlayerRepeatMode.all => PlayerRepeatMode.one,
      PlayerRepeatMode.one => PlayerRepeatMode.off,
    };
    state = state.copyWith(repeatMode: nextMode);
    unawaited(
      _sessionRepo.saveModes(
        shuffleEnabled: state.shuffleEnabled,
        repeatMode: nextMode,
      ),
    );
    unawaited(_preResolveNext());
  }

  void reorderUpcoming(int oldUpcomingIndex, int newUpcomingIndex) {
    if (state.currentIndex < 0) return;
    final base = state.currentIndex + 1;
    final from = base + oldUpcomingIndex;
    var to = base + newUpcomingIndex;
    if (from < base || from >= state.queue.length) return;
    if (to > from) to -= 1;
    to = to.clamp(base, state.queue.length - 1);

    final updated = List<Track>.of(state.queue);
    final moved = updated.removeAt(from);
    updated.insert(to, moved);
    state = state.copyWith(queue: updated);
    unawaited(_preResolveNext());
  }

  void removeUpcoming(int upcomingIndex) {
    if (state.currentIndex < 0) return;
    final target = state.currentIndex + 1 + upcomingIndex;
    if (target <= state.currentIndex || target >= state.queue.length) return;
    final updated = List<Track>.of(state.queue)..removeAt(target);
    state = state.copyWith(queue: updated);
    unawaited(_preResolveNext());
  }

  void clearUpcomingQueue() {
    if (state.currentIndex < 0 || state.queue.isEmpty) return;
    final updated = state.queue.sublist(0, state.currentIndex + 1);
    state = state.copyWith(queue: updated);
  }

  void clearError() {
    state = state.copyWith(clearError: true);
  }

  /// Starts a countdown sleep timer that fades out and pauses playback.
  void setSleepTimer(Duration duration) {
    if (duration <= Duration.zero) {
      cancelSleepTimer();
      return;
    }
    _sleepTimer?.cancel();
    _sleepTimerGeneration++;
    final gen = _sleepTimerGeneration;
    state = state.copyWith(
      sleepTimerRemaining: duration,
      sleepTimerEndOfTrack: false,
    );

    _sleepTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (gen != _sleepTimerGeneration) {
        timer.cancel();
        return;
      }
      final current = state.sleepTimerRemaining;
      if (current == null) {
        timer.cancel();
        return;
      }
      final next = current - const Duration(seconds: 1);
      if (next <= Duration.zero) {
        timer.cancel();
        unawaited(_expireSleepTimer(gen));
      } else {
        state = state.copyWith(sleepTimerRemaining: next);
      }
    });
  }

  /// Pauses playback automatically when the current track finishes.
  void setSleepTimerEndOfTrack() {
    _sleepTimer?.cancel();
    _sleepTimerGeneration++;
    state = state.copyWith(clearSleepTimer: true).copyWith(
          sleepTimerEndOfTrack: true,
        );
  }

  /// Cancels any active sleep timer and restores full player volume.
  void cancelSleepTimer() {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    _sleepTimerGeneration++;
    state = state.copyWith(clearSleepTimer: true);
    unawaited(_player.setVolume(1.0));
  }

  Future<void> _expireSleepTimer(int generation) async {
    state = state.copyWith(clearSleepTimer: true);
    try {
      if (_player.playing) {
        const steps = 8;
        for (var i = steps - 1; i >= 0; i--) {
          if (generation != _sleepTimerGeneration) {
            await _player.setVolume(1.0);
            return;
          }
          await _player.setVolume(i / steps);
          await Future<void>.delayed(const Duration(milliseconds: 220));
        }
        await _pauseOnly();
      }
    } finally {
      await _player.setVolume(1.0);
    }
  }

  void _flushListenProgress() {
    final track = _pendingListenTrack;
    final deltaMs = _pendingListenMs;
    _pendingListenMs = 0;
    if (track != null && deltaMs > 0) {
      _onListenProgress?.call(track, deltaMs);
    }
  }

  @override
  void dispose() {
    _sleepTimer?.cancel();
    _preResolveDelayTimer?.cancel();
    _flushListenProgress();
    for (final sub in _subscriptions) {
      sub.cancel();
    }
    super.dispose();
  }
}

final playerProvider =
    StateNotifierProvider<PlayerNotifier, AppPlayerState>((ref) {
  return PlayerNotifier(
    ref.watch(musicSourceProvider),
    ref.watch(sessionRepositoryProvider),
    ref.watch(audioHandlerProvider),
    downloadsRepo: ref.watch(downloadsRepositoryProvider),
    onTrackPlayed: (track) {
      ref.read(recentsProvider.notifier).recordPlay(track);
      ref.read(listeningStatsProvider.notifier).recordPlay(track);
    },
    onListenProgress: (track, deltaMs) {
      ref.read(listeningStatsProvider.notifier).addListenTime(track, deltaMs);
    },
  );
});
