import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:spotify_app/models/track.dart';
import 'package:spotify_app/ui/theme/colors.dart';
import 'package:spotify_app/ui/widgets/heart_button.dart';
import 'package:spotify_app/ui/widgets/press_scale.dart';

/// Spotify-styled track row with 4px rounded artwork, title, artist, heart, and menu.
class TrackTile extends StatelessWidget {
  const TrackTile({
    super.key,
    required this.track,
    required this.onTap,
    this.onTapDown,
    this.onMore,
    this.isActive = false,
    this.isLoading = false,
  });

  final Track track;
  final VoidCallback onTap;
  final VoidCallback? onTapDown;
  final VoidCallback? onMore;
  final bool isActive;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final subtitle = track.formattedDuration.isNotEmpty
        ? '${track.artist} • ${track.formattedDuration}'
        : track.artist;

    return PressScale(
      scaleFactor: 0.985,
      child: InkWell(
        onTapDown: onTapDown != null ? (_) => onTapDown!() : null,
        onTap: onTap,
        splashColor: AppColors.pressed.withValues(alpha: 0.45),
        highlightColor: AppColors.pressed.withValues(alpha: 0.3),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 4, 8),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: SizedBox(
                  width: 48,
                  height: 48,
                  child: track.thumbnailUrl.isNotEmpty
                      ? CachedNetworkImage(
                          imageUrl: track.thumbnailUrl,
                          fit: BoxFit.cover,
                          placeholder: (_, _) => const _ArtPlaceholder(),
                          errorWidget: (_, _, _) => const _ArtPlaceholder(),
                        )
                      : const _ArtPlaceholder(),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      track.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodyLarge?.copyWith(
                        color: isActive
                            ? AppColors.accentGreen
                            : AppColors.textPrimary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (isActive && isLoading)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 6),
                  child: SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.accentGreen,
                    ),
                  ),
                )
              else if (isActive)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 6),
                  child: Icon(
                    Icons.equalizer_rounded,
                    color: AppColors.accentGreen,
                    size: 20,
                  ),
                ),
              HeartButton(track: track, size: 20),
              if (onMore != null)
                IconButton(
                  onPressed: onMore,
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(
                    Icons.more_vert_rounded,
                    color: AppColors.iconSubdued,
                    size: 20,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ArtPlaceholder extends StatelessWidget {
  const _ArtPlaceholder();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.elevated,
      alignment: Alignment.center,
      child: const Icon(
        Icons.music_note_rounded,
        color: AppColors.iconSubdued,
        size: 22,
      ),
    );
  }
}
