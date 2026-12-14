import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spotify_app/models/track.dart';

enum PlayerRepeatMode {
  off,
  all,
  one;

  static PlayerRepeatMode fromName(String? value) {
    return switch (value) {
      'all' => PlayerRepeatMode.all,
      'one' => PlayerRepeatMode.one,
      _ => PlayerRepeatMode.off,
    };
  }
}

class SavedPlaybackSession {
  const SavedPlaybackSession({
    this.track,
    this.position = Duration.zero,
    this.sourceLabel = 'Search',
    this.shuffleEnabled = false,
    this.repeatMode = PlayerRepeatMode.off,
    this.autoplayEnabled = true,
  });

  final Track? track;
  final Duration position;
  final String sourceLabel;
  final bool shuffleEnabled;
  final PlayerRepeatMode repeatMode;
  final bool autoplayEnabled;
}

/// Persists the last played track metadata, playback position, and modes.
///
/// Stream URLs are never persisted.
class SessionRepository {
  SessionRepository(this._prefs);

  final SharedPreferences _prefs;

  static const _keyTrack = 'last_track_json';
  static const _keyPositionMs = 'last_position_ms';
  static const _keySourceLabel = 'last_source_label';
  static const _keyShuffle = 'shuffle_enabled';
  static const _keyRepeat = 'repeat_mode';
  static const _keyAutoplay = 'autoplay_enabled';

  SavedPlaybackSession load() {
    Track? track;
    final rawTrack = _prefs.getString(_keyTrack);
    if (rawTrack != null && rawTrack.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawTrack);
        if (decoded is Map<String, dynamic>) {
          final parsed = Track.fromMap(decoded);
          if (parsed.id.isNotEmpty && parsed.trackUrl.isNotEmpty) {
            track = parsed;
          }
        }
      } catch (_) {
        track = null;
      }
    }

    final posMs = _prefs.getInt(_keyPositionMs) ?? 0;
    final sourceLabel = _prefs.getString(_keySourceLabel) ?? 'Search';
    final shuffle = _prefs.getBool(_keyShuffle) ?? false;
    final repeat = PlayerRepeatMode.fromName(_prefs.getString(_keyRepeat));
    final autoplay = _prefs.getBool(_keyAutoplay) ?? true;

    return SavedPlaybackSession(
      track: track,
      position: Duration(milliseconds: posMs < 0 ? 0 : posMs),
      sourceLabel: sourceLabel,
      shuffleEnabled: shuffle,
      repeatMode: repeat,
      autoplayEnabled: autoplay,
    );
  }

  Future<void> saveTrackAndPosition({
    required Track track,
    required Duration position,
    required String sourceLabel,
  }) async {
    await Future.wait([
      _prefs.setString(_keyTrack, jsonEncode(track.toMap())),
      _prefs.setInt(_keyPositionMs, position.inMilliseconds),
      _prefs.setString(_keySourceLabel, sourceLabel),
    ]);
  }

  Future<void> savePosition(Duration position) async {
    await _prefs.setInt(_keyPositionMs, position.inMilliseconds);
  }

  Future<void> saveModes({
    required bool shuffleEnabled,
    required PlayerRepeatMode repeatMode,
    bool? autoplayEnabled,
  }) async {
    await Future.wait([
      _prefs.setBool(_keyShuffle, shuffleEnabled),
      _prefs.setString(_keyRepeat, repeatMode.name),
      if (autoplayEnabled != null) _prefs.setBool(_keyAutoplay, autoplayEnabled),
    ]);
  }
}
