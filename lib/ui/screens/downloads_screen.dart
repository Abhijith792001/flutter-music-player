import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spotify_app/providers/downloads_provider.dart';
import 'package:spotify_app/providers/player_provider.dart';
import 'package:spotify_app/ui/theme/colors.dart';
import 'package:spotify_app/ui/widgets/mini_player.dart';
import 'package:spotify_app/ui/widgets/playlist_sheets.dart';
import 'package:spotify_app/ui/widgets/press_scale.dart';
import 'package:spotify_app/ui/widgets/track_tile.dart';

/// Offline Downloads screen displaying active download progress and locally
/// cached audio tracks playable without an internet connection.
class DownloadsScreen extends ConsumerWidget {
  const DownloadsScreen({super.key});

  Future<void> _confirmClearAll(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.elevated,
        title: const Text('Remove all downloads?'),
        content: const Text(
          'This will delete all downloaded audio files from your device.',
          style: TextStyle(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text(
              'Cancel',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.accentGreen,
              foregroundColor: AppColors.black,
              shape: const StadiumBorder(),
            ),
            child: const Text(
              'Remove',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(downloadsProvider.notifier).clearAll();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final downloads = ref.watch(downloadsProvider);
    final activeList = downloads.activeList;
    final tracks = downloads.tracks;
    final playerState = ref.watch(playerProvider);
    final textTheme = Theme.of(context).textTheme;

    final countLabel = activeList.isNotEmpty
        ? 'Downloading ${activeList.length} • ${tracks.length} saved (${downloads.formattedTotalSize})'
        : tracks.isEmpty
            ? '0 songs'
            : '${tracks.length} ${tracks.length == 1 ? 'song' : 'songs'} • ${downloads.formattedTotalSize}';

    final isPlayingDownloads = playerState.isPlaying &&
        playerState.sourceLabel == 'Downloads' &&
        tracks.any((t) => t.id == playerState.currentTrack?.id);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          CustomScrollView(
            slivers: [
              SliverAppBar(
                expandedHeight: 200,
                pinned: true,
                backgroundColor: const Color(0xFF0E4D36),
                actions: [
                  if (tracks.isNotEmpty)
                    IconButton(
                      tooltip: 'Clear all downloads',
                      onPressed: () => _confirmClearAll(context, ref),
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        color: AppColors.textPrimary,
                      ),
                    ),
                ],
                flexibleSpace: FlexibleSpaceBar(
                  titlePadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  title: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Downloads',
                        style: textTheme.headlineMedium?.copyWith(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        countLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodySmall?.copyWith(
                          color: AppColors.textPrimary.withValues(alpha: 0.8),
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                  background: Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0xFF147D54),
                          Color(0xFF0C3B28),
                          AppColors.background,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              if (downloads.errorMessage != null)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.error.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: AppColors.error.withValues(alpha: 0.4),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.error_outline_rounded,
                            color: AppColors.error,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              downloads.errorMessage!,
                              style: textTheme.bodySmall?.copyWith(
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            onPressed: () => ref
                                .read(downloadsProvider.notifier)
                                .clearError(),
                            icon: const Icon(
                              Icons.close_rounded,
                              size: 18,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              if (activeList.isNotEmpty) ...[
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
                    child: Text(
                      'Downloading now',
                      style: textTheme.titleSmall?.copyWith(
                        color: AppColors.accentGreen,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                SliverList.builder(
                  itemCount: activeList.length,
                  itemBuilder: (_, index) {
                    final item = activeList[index];
                    final pct = (item.progress * 100).round();
                    return Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 6,
                      ),
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: SizedBox(
                                width: 44,
                                height: 44,
                                child: item.track.thumbnailUrl.isNotEmpty
                                    ? CachedNetworkImage(
                                        imageUrl: item.track.thumbnailUrl,
                                        fit: BoxFit.cover,
                                      )
                                    : Container(
                                        color: AppColors.elevated,
                                        child: const Icon(
                                          Icons.music_note_rounded,
                                          color: AppColors.iconSubdued,
                                        ),
                                      ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.track.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.bodyMedium?.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${item.statusLabel} • $pct%',
                                    style: textTheme.bodySmall?.copyWith(
                                      color: AppColors.accentGreen,
                                      fontSize: 11.5,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(3),
                                    child: LinearProgressIndicator(
                                      value: item.progress,
                                      minHeight: 4,
                                      backgroundColor: AppColors.elevated,
                                      valueColor:
                                          const AlwaysStoppedAnimation<Color>(
                                        AppColors.accentGreen,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ],
              if (tracks.isEmpty && activeList.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.download_for_offline_outlined,
                            size: 54,
                            color: AppColors.iconSubdued,
                          ),
                          const SizedBox(height: 14),
                          Text(
                            'No offline songs yet',
                            textAlign: TextAlign.center,
                            style: textTheme.titleMedium,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Tap the menu on any song or playlist and choose Download to listen offline.',
                            textAlign: TextAlign.center,
                            style: textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              else if (tracks.isNotEmpty) ...[
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.accentGreen.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.offline_pin_rounded,
                                size: 15,
                                color: AppColors.accentGreen,
                              ),
                              SizedBox(width: 5),
                              Text(
                                'Offline ready',
                                style: TextStyle(
                                  color: AppColors.accentGreen,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Spacer(),
                        IconButton(
                          tooltip: 'Shuffle Downloads',
                          onPressed: () {
                            final notifier = ref.read(playerProvider.notifier);
                            if (!playerState.shuffleEnabled) {
                              notifier.toggleShuffle();
                            }
                            notifier.playFromList(
                              tracks,
                              0,
                              sourceLabel: 'Downloads',
                            );
                          },
                          icon: Icon(
                            Icons.shuffle_rounded,
                            color: playerState.shuffleEnabled
                                ? AppColors.accentGreen
                                : AppColors.iconSubdued,
                            size: 28,
                          ),
                        ),
                        const SizedBox(width: 10),
                        PressScale(
                          scaleFactor: 0.92,
                          onTap: () {
                            final notifier = ref.read(playerProvider.notifier);
                            if (isPlayingDownloads) {
                              notifier.togglePlayPause();
                            } else {
                              notifier.playFromList(
                                tracks,
                                0,
                                sourceLabel: 'Downloads',
                              );
                            }
                          },
                          child: Container(
                            width: 54,
                            height: 54,
                            decoration: const BoxDecoration(
                              color: AppColors.accentGreen,
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: Icon(
                              isPlayingDownloads
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              color: AppColors.black,
                              size: 32,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.only(bottom: 92),
                  sliver: SliverList.builder(
                    itemCount: tracks.length,
                    itemBuilder: (context, index) {
                      final track = tracks[index];
                      final isActive = playerState.currentTrack == track;
                      return TrackTile(
                        track: track,
                        isActive: isActive,
                        isLoading: isActive && playerState.isLoading,
                        onTap: () {
                          ref.read(playerProvider.notifier).playFromList(
                                tracks,
                                index,
                                sourceLabel: 'Downloads',
                              );
                        },
                        onMore: () =>
                            showTrackOptionsSheet(context, ref, track),
                      );
                    },
                  ),
                ),
              ],
            ],
          ),
          const Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: SafeArea(
              top: false,
              maintainBottomViewPadding: true,
              child: MiniPlayer(),
            ),
          ),
        ],
      ),
    );
  }
}
