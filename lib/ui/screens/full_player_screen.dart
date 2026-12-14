import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spotify_app/data/session_repository.dart';
import 'package:spotify_app/models/track.dart';
import 'package:spotify_app/providers/downloads_provider.dart';
import 'package:spotify_app/providers/liked_songs_provider.dart';
import 'package:spotify_app/providers/player_provider.dart';
import 'package:spotify_app/ui/screens/queue_screen.dart';
import 'package:spotify_app/ui/theme/colors.dart';
import 'package:spotify_app/ui/widgets/heart_button.dart';
import 'package:spotify_app/ui/widgets/playlist_sheets.dart';
import 'package:spotify_app/ui/widgets/press_scale.dart';

/// Full-screen Spotify-style audio player with dynamic palette gradient,
/// Hero artwork, smooth seek bar, and playback controls.
class FullPlayerScreen extends ConsumerStatefulWidget {
  const FullPlayerScreen({super.key});

  static Future<void> open(BuildContext context) {
    return Navigator.of(context).push(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 300),
        reverseTransitionDuration: const Duration(milliseconds: 260),
        pageBuilder: (_, _, _) => const FullPlayerScreen(),
        transitionsBuilder: (_, animation, _, child) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic,
          );
          return SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 1),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          );
        },
      ),
    );
  }

  @override
  ConsumerState<FullPlayerScreen> createState() => _FullPlayerScreenState();
}

class _FullPlayerScreenState extends ConsumerState<FullPlayerScreen> {
  double? _dragValueMs;
  double _dragDownOffset = 0;

  String _formatTime(Duration duration) {
    final total = duration.inSeconds < 0 ? 0 : duration.inSeconds;
    final hours = total ~/ 3600;
    final minutes = (total % 3600) ~/ 60;
    final seconds = total % 60;
    final ss = seconds.toString().padLeft(2, '0');
    if (hours > 0) {
      final mm = minutes.toString().padLeft(2, '0');
      return '$hours:$mm:$ss';
    }
    return '$minutes:$ss';
  }

  void _showSleepTimerSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) {
        return Consumer(
          builder: (context, sheetRef, _) {
            final ps = sheetRef.watch(playerProvider);
            final notifier = sheetRef.read(playerProvider.notifier);
            const durations = [
              (Duration(minutes: 5), '5 minutes'),
              (Duration(minutes: 10), '10 minutes'),
              (Duration(minutes: 15), '15 minutes'),
              (Duration(minutes: 30), '30 minutes'),
              (Duration(minutes: 45), '45 minutes'),
              (Duration(hours: 1), '1 hour'),
            ];

            return ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * 0.85,
              ),
              child: SafeArea(
                top: false,
                maintainBottomViewPadding: true,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(height: 10),
                      Container(
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: AppColors.iconSubdued.withValues(alpha: 0.4),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.bedtime_rounded,
                              color: AppColors.accentGreen,
                              size: 22,
                            ),
                            const SizedBox(width: 10),
                            Text(
                              'Sleep timer',
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            const Spacer(),
                            if (ps.hasSleepTimer)
                              Text(
                                ps.sleepTimerEndOfTrack
                                    ? 'End of track'
                                    : _formatTime(ps.sleepTimerRemaining!),
                                style: const TextStyle(
                                  color: AppColors.accentGreen,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                ),
                              ),
                          ],
                        ),
                      ),
                      const Divider(height: 1),
                      if (ps.hasSleepTimer) ...[
                        ListTile(
                          leading: const Icon(
                            Icons.timer_off_outlined,
                            color: AppColors.error,
                          ),
                          title: const Text(
                            'Turn off timer',
                            style: TextStyle(
                              color: AppColors.error,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          onTap: () {
                            notifier.cancelSleepTimer();
                            Navigator.pop(sheetContext);
                          },
                        ),
                        const Divider(height: 1),
                      ],
                      for (final (dur, label) in durations)
                        ListTile(
                          title: Text(label),
                          onTap: () {
                            notifier.setSleepTimer(dur);
                            Navigator.pop(sheetContext);
                          },
                        ),
                      ListTile(
                        title: const Text('End of track'),
                        trailing: ps.sleepTimerEndOfTrack
                            ? const Icon(
                                Icons.check_rounded,
                                color: AppColors.accentGreen,
                              )
                            : null,
                        onTap: () {
                          notifier.setSleepTimerEndOfTrack();
                          Navigator.pop(sheetContext);
                        },
                      ),
                      const SizedBox(height: 8),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _handleDownloadToggle(Track track, bool isDownloaded) async {
    final notifier = ref.read(downloadsProvider.notifier);
    if (isDownloaded) {
      await notifier.removeDownload(track.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Removed from Downloads'),
            backgroundColor: AppColors.elevated,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Downloading "${track.title}"...'),
          backgroundColor: AppColors.elevated,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
    final ok = await notifier.downloadTrack(track);
    if (mounted) {
      final msg = ok
          ? 'Saved "${track.title}" for offline'
          : (ref.read(downloadsProvider).errorMessage ??
              'Could not download "${track.title}"');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(msg),
          backgroundColor: AppColors.elevated,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _openOptionsSheet(Track track) {
    final isLiked = ref.read(isTrackLikedProvider(track.id));
    final isDownloaded = ref.read(isTrackDownloadedProvider(track.id));
    final isDownloading =
        ref.read(trackDownloadProgressProvider(track.id)) != null;
    final playerState = ref.read(playerProvider);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) {
        return ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.85,
          ),
          child: SafeArea(
            top: false,
            maintainBottomViewPadding: true,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 8),
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.iconSubdued.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              ListTile(
                leading: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: SizedBox(
                    width: 44,
                    height: 44,
                    child: track.thumbnailUrl.isNotEmpty
                        ? CachedNetworkImage(
                            imageUrl: track.thumbnailUrl,
                            fit: BoxFit.cover,
                          )
                        : Container(color: AppColors.elevated),
                  ),
                ),
                title: Text(
                  track.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  track.artist,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppColors.textSecondary),
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: Icon(
                  isLiked
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  color: isLiked ? AppColors.accentGreen : AppColors.textPrimary,
                ),
                title: Text(isLiked ? 'Remove from Liked Songs' : 'Like song'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  ref.read(likedSongsProvider.notifier).toggleLike(track);
                },
              ),
              ListTile(
                leading: const Icon(
                  Icons.playlist_add_rounded,
                  color: AppColors.textPrimary,
                ),
                title: const Text('Add to playlist'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  showAddToPlaylistSheet(context, ref, track);
                },
              ),
              ListTile(
                leading: Icon(
                  isDownloaded
                      ? Icons.download_done_rounded
                      : Icons.download_for_offline_outlined,
                  color: isDownloaded
                      ? AppColors.accentGreen
                      : AppColors.textPrimary,
                ),
                title: Text(
                  isDownloading
                      ? 'Downloading...'
                      : isDownloaded
                          ? 'Remove download'
                          : 'Download for offline',
                ),
                onTap: isDownloading
                    ? null
                    : () {
                        Navigator.pop(sheetContext);
                        _handleDownloadToggle(track, isDownloaded);
                      },
              ),
              ListTile(
                leading: Icon(
                  playerState.hasSleepTimer
                      ? Icons.bedtime_rounded
                      : Icons.bedtime_outlined,
                  color: playerState.hasSleepTimer
                      ? AppColors.accentGreen
                      : AppColors.textPrimary,
                ),
                title: const Text('Sleep timer'),
                subtitle: playerState.hasSleepTimer
                    ? Text(
                        playerState.sleepTimerEndOfTrack
                            ? 'Stops at end of track'
                            : 'Stops in ${_formatTime(playerState.sleepTimerRemaining!)}',
                        style: const TextStyle(color: AppColors.accentGreen),
                      )
                    : null,
                onTap: () {
                  Navigator.pop(sheetContext);
                  _showSleepTimerSheet();
                },
              ),
              ListTile(
                leading: Icon(
                  playerState.autoplayEnabled
                      ? Icons.all_inclusive_rounded
                      : Icons.sync_disabled_rounded,
                  color: playerState.autoplayEnabled
                      ? AppColors.accentGreen
                      : AppColors.textPrimary,
                ),
                title: const Text('Autoplay (Song Radio)'),
                subtitle: Text(
                  playerState.autoplayEnabled
                      ? 'On • Plays similar songs after queue ends'
                      : 'Off',
                  style: TextStyle(
                    color: playerState.autoplayEnabled
                        ? AppColors.accentGreen
                        : AppColors.textSecondary,
                  ),
                ),
                onTap: () {
                  Navigator.pop(sheetContext);
                  ref.read(playerProvider.notifier).toggleAutoplay();
                },
              ),
              ListTile(
                leading: const Icon(
                  Icons.queue_music_rounded,
                  color: AppColors.textPrimary,
                ),
                title: const Text('Go to Queue'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const QueueScreen(),
                    ),
                  );
                },
              ),
              const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final playerState = ref.watch(playerProvider);
    final track = playerState.currentTrack;

    if (track == null) {
      return const Scaffold(backgroundColor: AppColors.background);
    }

    final topColor = playerState.dominantColor ?? AppColors.playerDefaultTint;
    final textTheme = Theme.of(context).textTheme;

    final durationMs = playerState.duration.inMilliseconds.toDouble();
    final maxMs = durationMs > 0 ? durationMs : 1.0;
    final rawPosMs =
        _dragValueMs ?? playerState.position.inMilliseconds.toDouble();
    final sliderValue = rawPosMs.clamp(0.0, maxMs);

    final displayPosition = Duration(milliseconds: sliderValue.round());
    final displayRemaining = Duration(
      milliseconds: (maxMs - sliderValue).clamp(0.0, maxMs).round(),
    );

    return GestureDetector(
      onVerticalDragUpdate: (details) {
        if (details.delta.dy > 0 || _dragDownOffset > 0) {
          setState(() {
            _dragDownOffset =
                (_dragDownOffset + details.delta.dy).clamp(0.0, 220.0);
          });
        }
      },
      onVerticalDragEnd: (details) {
        final velocity = details.primaryVelocity ?? 0;
        if (_dragDownOffset > 110 || velocity > 500) {
          Navigator.of(context).pop();
        } else {
          setState(() => _dragDownOffset = 0);
        }
      },
      child: Transform.translate(
        offset: Offset(0, _dragDownOffset * 0.45),
        child: Scaffold(
          backgroundColor: AppColors.background,
          resizeToAvoidBottomInset: false,
          body: AnimatedContainer(
            duration: const Duration(milliseconds: 450),
            curve: Curves.easeInOut,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0.0, 0.55, 1.0],
                colors: [
                  topColor,
                  Color.lerp(topColor, AppColors.background, 0.6) ??
                      AppColors.background,
                  AppColors.background,
                ],
              ),
            ),
            child: SafeArea(
              maintainBottomViewPadding: true,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  children: [
                    const SizedBox(height: 6),
                    _TopBar(
                      sourceLabel: playerState.sourceLabel,
                      onCollapse: () => Navigator.of(context).pop(),
                      onMore: () => _openOptionsSheet(track),
                    ),
                    const Spacer(flex: 1),
                    Flexible(
                      flex: 8,
                      child: _AlbumArtCard(track: track),
                    ),
                    const Spacer(flex: 1),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                track.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.headlineMedium?.copyWith(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                track.artist,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.bodyMedium?.copyWith(
                                  color: AppColors.textSecondary,
                                  fontSize: 15,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        HeartButton(track: track, size: 28),
                      ],
                    ),
                    const SizedBox(height: 14),
                    SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        trackHeight: 4,
                        activeTrackColor: AppColors.textPrimary,
                        inactiveTrackColor:
                            AppColors.textPrimary.withValues(alpha: 0.24),
                        thumbColor: AppColors.textPrimary,
                        overlayColor:
                            AppColors.textPrimary.withValues(alpha: 0.14),
                        thumbShape: RoundSliderThumbShape(
                          enabledThumbRadius: _dragValueMs != null ? 7 : 0,
                        ),
                        overlayShape: const RoundSliderOverlayShape(
                          overlayRadius: 16,
                        ),
                        trackShape: const RectangularSliderTrackShape(),
                      ),
                      child: Slider(
                        min: 0,
                        max: maxMs,
                        value: sliderValue,
                        onChanged: durationMs > 0
                            ? (v) => setState(() => _dragValueMs = v)
                            : null,
                        onChangeEnd: durationMs > 0
                            ? (v) {
                                setState(() => _dragValueMs = null);
                                ref
                                    .read(playerProvider.notifier)
                                    .seek(Duration(milliseconds: v.round()));
                              }
                            : null,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            _formatTime(displayPosition),
                            style: textTheme.bodySmall?.copyWith(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                          Text(
                            '-${_formatTime(displayRemaining)}',
                            style: textTheme.bodySmall?.copyWith(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    _ControlsRow(playerState: playerState),
                    const SizedBox(height: 18),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            InkWell(
                              borderRadius: BorderRadius.circular(20),
                              onTap: _showSleepTimerSheet,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 6,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      playerState.hasSleepTimer
                                          ? Icons.bedtime_rounded
                                          : Icons.bedtime_outlined,
                                      color: playerState.hasSleepTimer
                                          ? AppColors.accentGreen
                                          : AppColors.textPrimary,
                                      size: 22,
                                    ),
                                    if (playerState.hasSleepTimer) ...[
                                      const SizedBox(width: 6),
                                      Text(
                                        playerState.sleepTimerEndOfTrack
                                            ? 'End of track'
                                            : _formatTime(
                                                playerState
                                                    .sleepTimerRemaining!,
                                              ),
                                        style: const TextStyle(
                                          color: AppColors.accentGreen,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          fontFeatures: [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                            if (playerState.hasSleepTimer)
                              IconButton(
                                tooltip: 'Turn off sleep timer',
                                visualDensity: VisualDensity.compact,
                                onPressed: () {
                                  ref
                                      .read(playerProvider.notifier)
                                      .cancelSleepTimer();
                                  ScaffoldMessenger.of(context)
                                    ..hideCurrentSnackBar()
                                    ..showSnackBar(
                                      const SnackBar(
                                        content: Text('Sleep timer turned off'),
                                        backgroundColor: AppColors.elevated,
                                        behavior: SnackBarBehavior.floating,
                                      ),
                                    );
                                },
                                icon: const Icon(
                                  Icons.close_rounded,
                                  color: AppColors.accentGreen,
                                  size: 18,
                                ),
                              ),
                          ],
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Builder(
                              builder: (context) {
                                final isDownloaded = ref.watch(
                                  isTrackDownloadedProvider(track.id),
                                );
                                final dlProgress = ref.watch(
                                  trackDownloadProgressProvider(track.id),
                                );
                                if (dlProgress != null) {
                                  return Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            value: dlProgress,
                                            strokeWidth: 2,
                                            color: AppColors.accentGreen,
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          '${(dlProgress * 100).round()}%',
                                          style: const TextStyle(
                                            color: AppColors.accentGreen,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                }
                                return IconButton(
                                  tooltip: isDownloaded
                                      ? 'Downloaded for offline'
                                      : 'Download for offline',
                                  onPressed: () =>
                                      _handleDownloadToggle(track, isDownloaded),
                                  icon: Icon(
                                    isDownloaded
                                        ? Icons.download_done_rounded
                                        : Icons.download_for_offline_outlined,
                                    color: isDownloaded
                                        ? AppColors.accentGreen
                                        : AppColors.textPrimary,
                                    size: 22,
                                  ),
                                );
                              },
                            ),
                            IconButton(
                              tooltip: 'Queue',
                              onPressed: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => const QueueScreen(),
                                  ),
                                );
                              },
                              icon: const Icon(
                                Icons.queue_music_rounded,
                                color: AppColors.textPrimary,
                                size: 24,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.sourceLabel,
    required this.onCollapse,
    required this.onMore,
  });

  final String sourceLabel;
  final VoidCallback onCollapse;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      children: [
        IconButton(
          onPressed: onCollapse,
          icon: const Icon(
            Icons.keyboard_arrow_down_rounded,
            color: AppColors.textPrimary,
            size: 32,
          ),
        ),
        Expanded(
          child: Text(
            'Playing from $sourceLabel',
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.labelMedium?.copyWith(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
        ),
        IconButton(
          onPressed: onMore,
          icon: const Icon(
            Icons.more_vert_rounded,
            color: AppColors.textPrimary,
            size: 24,
          ),
        ),
      ],
    );
  }
}

class _AlbumArtCard extends StatelessWidget {
  const _AlbumArtCard({required this.track});

  final Track track;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1,
      child: Hero(
        tag: 'player-art-${track.id}',
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            boxShadow: [
              BoxShadow(
                color: AppColors.black.withValues(alpha: 0.45),
                blurRadius: 28,
                offset: const Offset(0, 14),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: track.thumbnailUrl.isNotEmpty
              ? CachedNetworkImage(
                  imageUrl: track.thumbnailUrl,
                  fit: BoxFit.cover,
                  placeholder: (_, _) => const _FullArtFallback(),
                  errorWidget: (_, _, _) => const _FullArtFallback(),
                )
              : const _FullArtFallback(),
        ),
      ),
    );
  }
}

class _FullArtFallback extends StatelessWidget {
  const _FullArtFallback();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.elevated,
      alignment: Alignment.center,
      child: const Icon(
        Icons.music_note_rounded,
        color: AppColors.iconSubdued,
        size: 72,
      ),
    );
  }
}

class _ControlsRow extends ConsumerWidget {
  const _ControlsRow({required this.playerState});

  final AppPlayerState playerState;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(playerProvider.notifier);
    final shuffleActive = playerState.shuffleEnabled;
    final repeatMode = playerState.repeatMode;
    final repeatActive = repeatMode != PlayerRepeatMode.off;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        _ModeButton(
          active: shuffleActive,
          onTap: notifier.toggleShuffle,
          icon: Icon(
            Icons.shuffle_rounded,
            size: 24,
            color:
                shuffleActive ? AppColors.accentGreen : AppColors.textPrimary,
          ),
        ),
        PressScale(
          onTap: playerState.hasPrevious ? notifier.previous : null,
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Icon(
              Icons.skip_previous_rounded,
              size: 40,
              color: playerState.hasPrevious
                  ? AppColors.textPrimary
                  : AppColors.iconSubdued.withValues(alpha: 0.45),
            ),
          ),
        ),
        PressScale(
          onTap: notifier.togglePlayPause,
          scaleFactor: 0.93,
          child: Container(
            width: 66,
            height: 66,
            decoration: const BoxDecoration(
              color: AppColors.textPrimary,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: playerState.isLoading
                ? const SizedBox(
                    width: 26,
                    height: 26,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.8,
                      color: AppColors.black,
                    ),
                  )
                : Icon(
                    playerState.isPlaying
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded,
                    color: AppColors.black,
                    size: 38,
                  ),
          ),
        ),
        PressScale(
          onTap: playerState.hasNext ? notifier.next : null,
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Icon(
              Icons.skip_next_rounded,
              size: 40,
              color: playerState.hasNext
                  ? AppColors.textPrimary
                  : AppColors.iconSubdued.withValues(alpha: 0.45),
            ),
          ),
        ),
        _ModeButton(
          active: repeatActive,
          onTap: notifier.cycleRepeatMode,
          icon: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Icon(
                Icons.repeat_rounded,
                size: 24,
                color:
                    repeatActive ? AppColors.accentGreen : AppColors.textPrimary,
              ),
              if (repeatMode == PlayerRepeatMode.one)
                Positioned(
                  right: -4,
                  top: -3,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 3.5),
                    decoration: const BoxDecoration(
                      color: AppColors.accentGreen,
                      shape: BoxShape.circle,
                    ),
                    child: const Text(
                      '1',
                      style: TextStyle(
                        color: AppColors.black,
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ModeButton extends StatelessWidget {
  const _ModeButton({
    required this.active,
    required this.onTap,
    required this.icon,
  });

  final bool active;
  final VoidCallback onTap;
  final Widget icon;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            icon,
            const SizedBox(height: 3),
            AnimatedOpacity(
              opacity: active ? 1.0 : 0.0,
              duration: const Duration(milliseconds: 160),
              child: Container(
                width: 4,
                height: 4,
                decoration: const BoxDecoration(
                  color: AppColors.accentGreen,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
