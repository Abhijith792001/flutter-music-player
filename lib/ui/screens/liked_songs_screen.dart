import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spotify_app/providers/downloads_provider.dart';
import 'package:spotify_app/providers/liked_songs_provider.dart';
import 'package:spotify_app/providers/player_provider.dart';
import 'package:spotify_app/ui/theme/colors.dart';
import 'package:spotify_app/ui/widgets/mini_player.dart';
import 'package:spotify_app/ui/widgets/playlist_sheets.dart';
import 'package:spotify_app/ui/widgets/press_scale.dart';
import 'package:spotify_app/ui/widgets/track_tile.dart';

/// Screen displaying all user-liked songs with a Spotify gradient header,
/// Play / Shuffle controls, and live updates when unliking.
class LikedSongsScreen extends ConsumerWidget {
  const LikedSongsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final likedTracks = ref.watch(likedSongsProvider);
    final playerState = ref.watch(playerProvider);
    final textTheme = Theme.of(context).textTheme;
    final countLabel =
        '${likedTracks.length} ${likedTracks.length == 1 ? 'song' : 'songs'}';

    final isPlayingLiked = playerState.isPlaying &&
        playerState.sourceLabel == 'Liked Songs' &&
        likedTracks.any((t) => t.id == playerState.currentTrack?.id);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          CustomScrollView(
            slivers: [
              SliverAppBar(
                expandedHeight: 210,
                pinned: true,
                backgroundColor: AppColors.likedGradientStart,
                flexibleSpace: FlexibleSpaceBar(
                  titlePadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  title: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Liked Songs',
                        style: textTheme.headlineMedium?.copyWith(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        countLabel,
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
                          AppColors.likedGradientStart,
                          AppColors.likedGradientMid,
                          AppColors.background,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              if (likedTracks.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.favorite_border_rounded,
                            size: 52,
                            color: AppColors.iconSubdued,
                          ),
                          const SizedBox(height: 14),
                          Text(
                            'Songs you like will appear here',
                            textAlign: TextAlign.center,
                            style: textTheme.titleMedium,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Tap the heart icon on any track to save it to your Liked Songs.',
                            textAlign: TextAlign.center,
                            style: textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              else ...[
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                    child: Row(
                      children: [
                        Builder(
                          builder: (context) {
                            final downloads = ref.watch(downloadsProvider);
                            final allSaved = likedTracks
                                .every((t) => downloads.isDownloaded(t.id));
                            return IconButton(
                              tooltip: allSaved
                                  ? 'All liked songs downloaded'
                                  : 'Download Liked Songs',
                              onPressed: allSaved
                                  ? null
                                  : () async {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'Downloading Liked Songs...',
                                          ),
                                          backgroundColor: AppColors.elevated,
                                          behavior: SnackBarBehavior.floating,
                                        ),
                                      );
                                      await ref
                                          .read(downloadsProvider.notifier)
                                          .downloadTracks(likedTracks);
                                    },
                              icon: Icon(
                                allSaved
                                    ? Icons.download_done_rounded
                                    : Icons.download_for_offline_outlined,
                                color: allSaved
                                    ? AppColors.accentGreen
                                    : AppColors.iconSubdued,
                                size: 26,
                              ),
                            );
                          },
                        ),
                        const Spacer(),
                        IconButton(
                          tooltip: 'Shuffle Liked Songs',
                          onPressed: () {
                            final notifier = ref.read(playerProvider.notifier);
                            if (!playerState.shuffleEnabled) {
                              notifier.toggleShuffle();
                            }
                            notifier.playFromList(
                              likedTracks,
                              0,
                              sourceLabel: 'Liked Songs',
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
                            if (isPlayingLiked) {
                              notifier.togglePlayPause();
                            } else {
                              notifier.playFromList(
                                likedTracks,
                                0,
                                sourceLabel: 'Liked Songs',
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
                              isPlayingLiked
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
                    itemCount: likedTracks.length,
                    itemBuilder: (context, index) {
                      final track = likedTracks[index];
                      final isActive = playerState.currentTrack == track;
                      return TrackTile(
                        track: track,
                        isActive: isActive,
                        isLoading: isActive && playerState.isLoading,
                        onTapDown: () => ref
                            .read(playerProvider.notifier)
                            .preResolveTrack(track),
                        onTap: () {
                          ref.read(playerProvider.notifier).playFromList(
                                likedTracks,
                                index,
                                sourceLabel: 'Liked Songs',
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
