import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';
import 'package:spotify_app/models/track.dart';

/// Custom [AudioHandler] bridging [AudioPlayer] and [PlayerNotifier] with
/// Android's MediaSession, lock screen, notification bar, and headset controls.
class AppAudioHandler extends BaseAudioHandler with SeekHandler {
  AppAudioHandler() {
    _subscriptions.add(
      player.playbackEventStream.listen((_) => _broadcastState()),
    );
    _subscriptions.add(
      player.playingStream.listen((_) => _broadcastState()),
    );
    _subscriptions.add(
      player.durationStream.listen((dur) {
        final current = mediaItem.value;
        if (current != null && dur != null && dur > Duration.zero) {
          mediaItem.add(current.copyWith(duration: dur));
        }
      }),
    );
  }

  final AudioPlayer player = AudioPlayer(
    useProxyForRequestHeaders: false,
    audioLoadConfiguration: const AudioLoadConfiguration(
      androidLoadControl: AndroidLoadControl(
        minBufferDuration: Duration(seconds: 15),
        maxBufferDuration: Duration(seconds: 45),
        bufferForPlaybackDuration: Duration(milliseconds: 500),
        bufferForPlaybackAfterRebufferDuration: Duration(milliseconds: 1200),
        prioritizeTimeOverSizeThresholds: true,
      ),
    ),
  );
  final List<StreamSubscription<dynamic>> _subscriptions = [];

  Future<void> Function()? onPlayRequested;
  Future<void> Function()? onPauseRequested;
  Future<void> Function()? onSkipToNextRequested;
  Future<void> Function()? onSkipToPreviousRequested;
  Future<void> Function(Duration position)? onSeekRequested;

  bool _isResolvingStream = false;

  void setNowPlaying(Track track) {
    mediaItem.add(
      MediaItem(
        id: track.id,
        title: track.title,
        artist: track.artist,
        duration: track.duration > Duration.zero ? track.duration : null,
        artUri: track.thumbnailUrl.isNotEmpty
            ? Uri.tryParse(track.thumbnailUrl)
            : null,
      ),
    );
    _broadcastState();
  }

  void setResolving(bool resolving) {
    if (_isResolvingStream == resolving) return;
    _isResolvingStream = resolving;
    _broadcastState();
  }

  @override
  Future<void> play() async {
    if (onPlayRequested != null) {
      await onPlayRequested!();
    } else {
      unawaited(player.play());
    }
  }

  @override
  Future<void> pause() async {
    if (onPauseRequested != null) {
      await onPauseRequested!();
    } else {
      await player.pause();
    }
  }

  @override
  Future<void> skipToNext() async {
    await onSkipToNextRequested?.call();
  }

  @override
  Future<void> skipToPrevious() async {
    await onSkipToPreviousRequested?.call();
  }

  @override
  Future<void> seek(Duration position) async {
    if (onSeekRequested != null) {
      await onSeekRequested!(position);
    } else {
      await player.seek(position);
    }
  }

  @override
  Future<void> click([MediaButton button = MediaButton.media]) async {
    switch (button) {
      case MediaButton.next:
        await skipToNext();
      case MediaButton.previous:
        await skipToPrevious();
      case MediaButton.media:
        if (player.playing) {
          await pause();
        } else {
          await play();
        }
    }
  }

  @override
  Future<void> stop() async {
    await player.pause();
    _isResolvingStream = false;
    playbackState.add(
      playbackState.value.copyWith(
        playing: false,
        processingState: AudioProcessingState.idle,
      ),
    );
    await super.stop();
  }

  void _broadcastState() {
    final playing = player.playing;
    final processing = _isResolvingStream
        ? AudioProcessingState.loading
        : switch (player.processingState) {
            ProcessingState.idle => mediaItem.value != null
                ? AudioProcessingState.ready
                : AudioProcessingState.idle,
            ProcessingState.loading => AudioProcessingState.loading,
            ProcessingState.buffering => AudioProcessingState.buffering,
            ProcessingState.ready => AudioProcessingState.ready,
            ProcessingState.completed => AudioProcessingState.completed,
          };

    playbackState.add(
      playbackState.value.copyWith(
        controls: [
          MediaControl.skipToPrevious,
          playing ? MediaControl.pause : MediaControl.play,
          MediaControl.skipToNext,
        ],
        systemActions: const {
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward,
          MediaAction.play,
          MediaAction.pause,
          MediaAction.playPause,
          MediaAction.skipToNext,
          MediaAction.skipToPrevious,
        },
        androidCompactActionIndices: const [0, 1, 2],
        processingState: processing,
        playing: playing,
        updatePosition: player.position,
        bufferedPosition: player.bufferedPosition,
        speed: player.speed,
      ),
    );
  }

  Future<void> disposeHandler() async {
    for (final sub in _subscriptions) {
      await sub.cancel();
    }
    await player.dispose();
  }
}
