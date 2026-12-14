import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spotify_app/providers/player_provider.dart';
import 'package:spotify_app/ui/screens/full_player_screen.dart';
import 'package:spotify_app/ui/theme/colors.dart';
import 'package:spotify_app/ui/widgets/heart_button.dart';

/// Persistent Spotify-style mini-player anchored above the bottom navigation bar.
class MiniPlayer extends ConsumerWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playerState = ref.watch(playerProvider);
    final track = playerState.currentTrack;
    if (track == null) return const SizedBox.shrink();

    final tint = playerState.dominantColor;
    final background = tint != null
        ? Color.lerp(AppColors.elevated, tint, 0.72) ?? AppColors.elevated
        : AppColors.elevated;

    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: GestureDetector(
        onTap: () {
          FocusManager.instance.primaryFocus?.unfocus();
          FullPlayerScreen.open(context);
        },
        onHorizontalDragEnd: (details) {
          final velocity = details.primaryVelocity ?? 0;
          if (velocity < -250) {
            ref.read(playerProvider.notifier).next();
          } else if (velocity > 250) {
            ref.read(playerProvider.notifier).previous();
          }
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(8),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                height: 58,
                child: Padding(
                  padding: const EdgeInsets.only(left: 8, right: 4),
                  child: Row(
                    children: [
                      Hero(
                        tag: 'player-art-${track.id}',
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: SizedBox(
                            width: 42,
                            height: 42,
                            child: track.thumbnailUrl.isNotEmpty
                                ? CachedNetworkImage(
                                    imageUrl: track.thumbnailUrl,
                                    fit: BoxFit.cover,
                                    placeholder: (_, _) =>
                                        const _MiniArtFallback(),
                                    errorWidget: (_, _, _) =>
                                        const _MiniArtFallback(),
                                  )
                                : const _MiniArtFallback(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              track.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.titleSmall?.copyWith(
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.w600,
                                fontSize: 13.5,
                              ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              track.artist,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.bodySmall?.copyWith(
                                color: AppColors.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      HeartButton(track: track, size: 22),
                      if (playerState.isLoading)
                        const Padding(
                          padding: EdgeInsets.all(10),
                          child: SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        )
                      else
                        IconButton(
                          onPressed: () => ref
                              .read(playerProvider.notifier)
                              .togglePlayPause(),
                          icon: Icon(
                            playerState.isPlaying
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            color: AppColors.textPrimary,
                            size: 28,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              SizedBox(
                height: 2,
                child: LinearProgressIndicator(
                  value: playerState.progress,
                  backgroundColor: AppColors.textPrimary.withValues(alpha: 0.2),
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    AppColors.accentGreen,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniArtFallback extends StatelessWidget {
  const _MiniArtFallback();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.surface,
      alignment: Alignment.center,
      child: const Icon(
        Icons.music_note_rounded,
        color: AppColors.iconSubdued,
        size: 20,
      ),
    );
  }
}
