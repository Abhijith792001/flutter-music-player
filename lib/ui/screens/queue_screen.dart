import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spotify_app/models/track.dart';
import 'package:spotify_app/providers/player_provider.dart';
import 'package:spotify_app/ui/theme/colors.dart';
import 'package:spotify_app/ui/widgets/heart_button.dart';

/// Queue screen showing "Now playing" and a reorderable "Next in queue" list.
class QueueScreen extends ConsumerWidget {
  const QueueScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playerState = ref.watch(playerProvider);
    final currentTrack = playerState.currentTrack;
    final upcoming = playerState.upcomingQueue;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        title: Text(
          'Queue',
          style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
        centerTitle: true,
        actions: [
          if (upcoming.isNotEmpty)
            TextButton(
              onPressed: () {
                ref.read(playerProvider.notifier).clearUpcomingQueue();
              },
              child: const Text(
                'Clear queue',
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ),
        ],
      ),
      body: SafeArea(
        top: false,
        maintainBottomViewPadding: true,
        child: currentTrack == null
          ? Center(
              child: Text(
                'Nothing in queue right now.',
                style: textTheme.bodyMedium?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Text(
                    'Now playing',
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                ),
                _NowPlayingTile(track: currentTrack),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 12, 0),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.all_inclusive_rounded,
                          size: 20,
                          color: playerState.autoplayEnabled
                              ? AppColors.accentGreen
                              : AppColors.iconSubdued,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Autoplay',
                                style: textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                'Play similar songs when queue ends',
                                style: textTheme.bodySmall?.copyWith(
                                  color: AppColors.textSecondary,
                                  fontSize: 11.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Switch.adaptive(
                          value: playerState.autoplayEnabled,
                          activeTrackColor: AppColors.accentGreen,
                          onChanged: (_) => ref
                              .read(playerProvider.notifier)
                              .toggleAutoplay(),
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: Text(
                    'Next in queue',
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                ),
                Expanded(
                  child: upcoming.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 32),
                            child: Text(
                              playerState.autoplayEnabled
                                  ? 'Queue is empty. Autoplay will pick similar songs when this track finishes.'
                                  : 'No upcoming tracks. Use "Add to queue" or "Play next" from any song menu.',
                              textAlign: TextAlign.center,
                              style: textTheme.bodySmall,
                            ),
                          ),
                        )
                      : ReorderableListView.builder(
                          buildDefaultDragHandles: false,
                          padding: const EdgeInsets.only(bottom: 24),
                          itemCount: upcoming.length,
                          onReorder: (oldIndex, newIndex) {
                            ref
                                .read(playerProvider.notifier)
                                .reorderUpcoming(oldIndex, newIndex);
                          },
                          itemBuilder: (context, index) {
                            final track = upcoming[index];
                            final queueIndex =
                                playerState.currentIndex + 1 + index;
                            return Dismissible(
                              key: ValueKey('queue-${track.id}-$queueIndex'),
                              direction: DismissDirection.endToStart,
                              background: Container(
                                color: AppColors.error.withValues(alpha: 0.85),
                                alignment: Alignment.centerRight,
                                padding: const EdgeInsets.only(right: 20),
                                child: const Icon(
                                  Icons.delete_outline_rounded,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              onDismissed: (_) {
                                ref
                                    .read(playerProvider.notifier)
                                    .removeUpcoming(index);
                              },
                              child: _QueueTrackTile(
                                track: track,
                                dragIndex: index,
                                onTap: () {
                                  ref
                                      .read(playerProvider.notifier)
                                      .jumpToQueueIndex(queueIndex);
                                },
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
      ),
    );
  }
}

class _NowPlayingTile extends StatelessWidget {
  const _NowPlayingTile({required this.track});

  final Track track;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Row(
        children: [
          _SmallArt(thumbnailUrl: track.thumbnailUrl),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  track.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodyLarge?.copyWith(
                    color: AppColors.accentGreen,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  track.artist,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall,
                ),
              ],
            ),
          ),
          HeartButton(track: track, size: 20),
        ],
      ),
    );
  }
}

class _QueueTrackTile extends StatelessWidget {
  const _QueueTrackTile({
    required this.track,
    required this.dragIndex,
    required this.onTap,
  });

  final Track track;
  final int dragIndex;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return InkWell(
      onTap: onTap,
      splashColor: AppColors.pressed.withValues(alpha: 0.45),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
        child: Row(
          children: [
            _SmallArt(thumbnailUrl: track.thumbnailUrl),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    track.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    track.artist,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            HeartButton(track: track, size: 20),
            ReorderableDragStartListener(
              index: dragIndex,
              child: const Padding(
                padding: EdgeInsets.all(8),
                child: Icon(
                  Icons.drag_handle_rounded,
                  color: AppColors.iconSubdued,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SmallArt extends StatelessWidget {
  const _SmallArt({required this.thumbnailUrl});

  final String thumbnailUrl;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: SizedBox(
        width: 48,
        height: 48,
        child: thumbnailUrl.isNotEmpty
            ? CachedNetworkImage(
                imageUrl: thumbnailUrl,
                fit: BoxFit.cover,
                placeholder: (_, _) => const _QueueArtFallback(),
                errorWidget: (_, _, _) => const _QueueArtFallback(),
              )
            : const _QueueArtFallback(),
      ),
    );
  }
}

class _QueueArtFallback extends StatelessWidget {
  const _QueueArtFallback();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.elevated,
      alignment: Alignment.center,
      child: const Icon(
        Icons.music_note_rounded,
        color: AppColors.iconSubdued,
        size: 20,
      ),
    );
  }
}
