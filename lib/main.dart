import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:newpipeextractor_dart/newpipeextractor_dart.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spotify_app/config.dart';
import 'package:spotify_app/data/app_audio_handler.dart';
import 'package:spotify_app/data/downloads_repository.dart';
import 'package:spotify_app/data/liked_songs_repository.dart';
import 'package:spotify_app/data/listening_stats_repository.dart';
import 'package:spotify_app/data/playlists_repository.dart';
import 'package:spotify_app/data/recents_repository.dart';
import 'package:spotify_app/data/search_history_repository.dart';
import 'package:spotify_app/providers/liked_songs_provider.dart';
import 'package:spotify_app/providers/player_provider.dart';
import 'package:spotify_app/ui/screens/main_shell.dart';
import 'package:spotify_app/ui/theme/colors.dart';
import 'package:spotify_app/ui/theme/theme.dart';

final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Hive.initFlutter();
  await Future.wait([
    LikedSongsRepository.openBox(),
    PlaylistsRepository.openBox(),
    RecentsRepository.openBox(),
    SearchHistoryRepository.openBox(),
    DownloadsRepository.openBox(),
    ListeningStatsRepository.openBox(),
  ]);
  final prefs = await SharedPreferences.getInstance();

  final audioHandler = await AudioService.init<AppAudioHandler>(
    builder: AppAudioHandler.new,
    config: const AudioServiceConfig(
      androidNotificationChannelId: kAudioNotificationChannelId,
      androidNotificationChannelName: kAudioNotificationChannelName,
      androidNotificationOngoing: false,
      androidStopForegroundOnPause: false,
      notificationColor: AppColors.accentGreen,
    ),
  );

  setReCaptchaNavigator((String challengeUrl) async {
    final nav = appNavigatorKey.currentState;
    if (nav == null) return;
    await nav.push(
      MaterialPageRoute<void>(
        builder: (_) => const ReCaptchaPage(),
        settings: RouteSettings(arguments: challengeUrl),
      ),
    );
  });

  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarDividerColor: Colors.transparent,
      systemNavigationBarIconBrightness: Brightness.light,
      systemNavigationBarContrastEnforced: false,
    ),
  );

  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        audioHandlerProvider.overrideWithValue(audioHandler),
      ],
      child: const SpotifyApp(),
    ),
  );
}

class SpotifyApp extends StatelessWidget {
  const SpotifyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: kAppName,
      debugShowCheckedModeBanner: false,
      navigatorKey: appNavigatorKey,
      theme: AppTheme.dark,
      home: const MainShell(),
    );
  }
}
