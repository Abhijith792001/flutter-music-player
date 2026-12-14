import 'dart:async';
import 'dart:math';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:palette_generator/palette_generator.dart';
import 'package:spotify_app/data/app_audio_handler.dart';
import 'package:spotify_app/data/music_source.dart';
import 'package:spotify_app/data/session_repository.dart';
import 'package:spotify_app/models/track.dart';
import 'package:spotify_app/providers/library_provider.dart';
import 'package:spotify_app/providers/liked_songs_provider.dart';
import 'package:spotify_app/providers/music_source_provider.dart';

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
    this.sourceLabel = 'Search',
    this.dominantColor,
    this.errorMessage,
  });

  final List<Track> queue;
  final int currentIndex;
  final bool isPlaying;
  final bool isLoading;
  final Duration position;
  final Duration duration;
  final bool shuffleEnabled;
  final PlayerRepeatMode repeatMode;
  final String sourceLabel;
  final Color? dominantColor;
  final String? errorMessage;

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
          (repeatMode == PlayerRepeatMode.all && queue.isNotEmpty));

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
    String? sourceLabel,
    Color? dominantColor,
    bool clearDominantColor = false,
    String? errorMessage,
    bool clearError = false,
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
      sourceLabel: sourceLabel ?? this.sourceLabel,
      dominantColor:
          clearDominantColor ? null : (dominantColor ?? this.dominantColor),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class _CachedStreamUrl {
  const _CachedStreamUrl(this.url, this.fetchedAt);
  final String url;
  final DateTime fetchedAt;

  bool get isFresh =>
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
    void Function(Track track)? onTrackPlayed,
  })  : _onTrackPlayed = onTrackPlayed,
        super(const AppPlayerState()) {
    _handler.onPlayRequested = _resumeOrPlay;
    _handler.onPauseRequested = _pauseOnly;
    _handler.onSkipToNextRequested = next;
    _handler.onSkipToPreviousRequested = previous;
    _handler.onSeekRequested = seek;
    _bindPlayerStreams();
    _restoreSession();
  }

  final MusicSource _source;
  final SessionRepository _sessionRepo;
  final AppAudioHandler _handler;
  final void Function(Track track)? _onTrackPlayed;
  AudioPlayer get _player => _handler.player;
  final List<StreamSubscription<dynamic>> _subscriptions = [];
  final Map<String, Color> _colorCache = {};
  final Map<String, _CachedStreamUrl> _streamCache = {};
  final Set<String> _preResolvingIds = {};
  final Random _random = Random();

  List<Track> _unshuffledQueue = [];
  int _playRequestToken = 0;
  bool _isTransitioning = false;
  bool _needsInitialLoad = false;
  DateTime _lastPositionPersist = DateTime.fromMillisecondsSinceEpoch(0);

  void _restoreSession() {
    final saved = _sessionRepo.load();
    if (saved.track == null) {
      state = state.copyWith(
        shuffleEnabled: saved.shuffleEnabled,
        repeatMode: saved.repeatMode,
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
      isPlaying: false,
      isLoading: false,
    );
    unawaited(_loadDominantColor(track));
  }

  void _bindPlayerStreams() {
    _subscriptions.add(
      _player.playingStream.listen((playing) {
        state = state.copyWith(isPlaying: playing);
        if (!playing && !_needsInitialLoad && state.currentTrack != null) {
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
        final now = DateTime.now();
        if (now.difference(_lastPositionPersist) >= const Duration(seconds: 5) &&
            state.currentTrack != null) {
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

    if (state.repeatMode == PlayerRepeatMode.one) {
      await _player.seek(Duration.zero);
      unawaited(_player.play());
      return;
    }

    final nextIdx = _computeNextIndex();
    if (nextIdx != null) {
      await _playQueueIndex(nextIdx);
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
    if (nextIdx == null) return;
    await _playQueueIndex(nextIdx);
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
    final track = state.queue[index];
    final token = ++_playRequestToken;
    _needsInitialLoad = false;
    _isTransitioning = true;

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
        unawaited(_preResolveNext());
      }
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
    final cached = _streamCache[track.id];
    final streamUrl = (cached != null && cached.isFresh)
        ? cached.url
        : await _resolveAndCache(track);
    if (token != _playRequestToken) return;

    try {
      await _setSourceAndPlay(
        track,
        streamUrl,
        initialPosition: initialPosition,
      );
    } on PlayerException catch (e) {
      if (token != _playRequestToken) return;
      _streamCache.clear();
      debugPrint(
        '[PlayerNotifier] Playback failed (${e.message}, code=${e.code}), re-resolving with headers...',
      );
      final retryUrl = await _resolveAndCache(track);
      if (token != _playRequestToken) return;
      try {
        await _setSourceAndPlay(
          track,
          retryUrl,
          headers: _source.streamHeaders,
          initialPosition: initialPosition,
        );
      } on PlayerException catch (e2) {
        if (token != _playRequestToken) return;
        _streamCache.remove(track.id);
        debugPrint(
          '[PlayerNotifier] Retry with headers failed (${e2.message}), trying fallback stream...',
        );
        final fallbackUrl = await _resolveAndCache(track);
        if (token != _playRequestToken) return;
        await _setSourceAndPlay(
          track,
          fallbackUrl,
          initialPosition: initialPosition,
        );
      }
    }
  }

  Future<String> _resolveAndCache(Track track) async {
    final url = await _source.resolveAudioUrl(track.trackUrl);
    _streamCache[track.id] = _CachedStreamUrl(url, DateTime.now());
    return url;
  }

  Future<void> _preResolveNext() async {
    final nextIdx = _computeNextIndex();
    if (nextIdx == null) return;
    final nextTrack = state.queue[nextIdx];
    final existing = _streamCache[nextTrack.id];
    if (existing != null && existing.isFresh) return;
    if (_preResolvingIds.contains(nextTrack.id)) return;

    _preResolvingIds.add(nextTrack.id);
    try {
      await _resolveAndCache(nextTrack);
    } catch (_) {
      // Pre-resolution failures are silent; real playback handles retries/errors.
    } finally {
      _preResolvingIds.remove(nextTrack.id);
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

    await _player.setAudioSource(
      source,
      initialPosition:
          initialPosition > Duration.zero ? initialPosition : Duration.zero,
    );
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

  @override
  void dispose() {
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
    onTrackPlayed: (track) {
      ref.read(recentsProvider.notifier).recordPlay(track);
    },
  );
});
