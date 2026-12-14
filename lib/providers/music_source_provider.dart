import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spotify_app/data/music_source.dart';
import 'package:spotify_app/data/newpipe_source.dart';

/// Provides the single [MusicSource] implementation used across the app.
final musicSourceProvider = Provider<MusicSource>((ref) {
  return NewPipeSource();
});
