import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spotify_app/models/local_playlist.dart';
import 'package:spotify_app/models/track.dart';
import 'package:spotify_app/providers/library_provider.dart';
import 'package:spotify_app/providers/liked_songs_provider.dart';
import 'package:spotify_app/providers/player_provider.dart';
import 'package:spotify_app/ui/screens/liked_songs_screen.dart';
import 'package:spotify_app/ui/screens/playlist_screen.dart';
import 'package:spotify_app/ui/theme/colors.dart';
import 'package:spotify_app/ui/widgets/playlist_sheets.dart';
import 'package:spotify_app/ui/widgets/press_scale.dart';
import 'package:spotify_app/ui/widgets/profile_avatar.dart';

/// Spotify-style Home screen with greeting, 2-column quick-access grid,
/// and horizontal carousels for Recently Played, Playlists, and Quick Picks.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key, required this.onSearchQuery});

  final ValueChanged<String> onSearchQuery;

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  static const _quickMixes = [
    ('Chill Lo-Fi Beats', 'Relaxing instrumental study & focus', Color(0xFF1E3264)),
    ('Pop Rising', 'Today\'s top hits & fresh tracks', Color(0xFF8D67AB)),
    ('Late Night Vibes', 'Smooth R&B and mellow synths', Color(0xFFBA5D07)),
    ('Acoustic Sessions', 'Stripped-back indie and folk', Color(0xFF608108)),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recents = ref.watch(recentsProvider);
    final liked = ref.watch(likedSongsProvider);
    final playlists = ref.watch(playlistsProvider);
    final textTheme = Theme.of(context).textTheme;

    // Build up to 6 tiles for the 2-column quick-access grid:
    // Liked Songs + playlists + recently played tracks.
    final quickTiles = <_QuickTileData>[
      _QuickTileData(
        title: 'Liked Songs',
        isLikedTile: true,
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const LikedSongsScreen()),
          );
        },
      ),
      for (final pl in playlists.take(2))
        _QuickTileData(
          title: pl.name,
          imageUrl: pl.displayCoverUrl,
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => PlaylistScreen.local(localPlaylistId: pl.id),
              ),
            );
          },
        ),
    ];

    for (var i = 0; i < recents.length && quickTiles.length < 6; i++) {
      final track = recents[i];
      quickTiles.add(
        _QuickTileData(
          title: track.title,
          imageUrl: track.thumbnailUrl,
          onTap: () {
            ref.read(playerProvider.notifier).playFromList(
                  recents,
                  i,
                  sourceLabel: 'Recently played',
                );
          },
        ),
      );
    }

    return SafeArea(
      bottom: false,
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
              child: Row(
                children: [
                  const ProfileAvatarButton(size: 34),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      _greeting(),
                      style: textTheme.headlineMedium,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Create playlist',
                    onPressed: () async {
                      final created =
                          await showCreatePlaylistDialog(context, ref);
                      if (created != null && context.mounted) {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => PlaylistScreen.local(
                              localPlaylistId: created.id,
                            ),
                          ),
                        );
                      }
                    },
                    icon: const Icon(
                      Icons.add_rounded,
                      color: AppColors.textPrimary,
                      size: 28,
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverGrid(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 3.1,
              ),
              delegate: SliverChildBuilderDelegate(
                (context, index) => _QuickAccessTile(data: quickTiles[index]),
                childCount: quickTiles.length,
              ),
            ),
          ),
          if (recents.isNotEmpty) ...[
            SliverToBoxAdapter(
              child: _SectionHeader(title: 'Recently played'),
            ),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 196,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: recents.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 12),
                  itemBuilder: (context, index) {
                    final Track track = recents[index];
                    return _CarouselCard(
                      title: track.title,
                      subtitle: track.artist,
                      imageUrl: track.thumbnailUrl,
                      onTap: () {
                        ref.read(playerProvider.notifier).playFromList(
                              recents,
                              index,
                              sourceLabel: 'Recently played',
                            );
                      },
                    );
                  },
                ),
              ),
            ),
          ],
          if (playlists.isNotEmpty || liked.isNotEmpty) ...[
            SliverToBoxAdapter(
              child: _SectionHeader(title: 'Your library'),
            ),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 196,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: playlists.length + (liked.isNotEmpty ? 1 : 0),
                  separatorBuilder: (_, _) => const SizedBox(width: 12),
                  itemBuilder: (context, index) {
                    if (liked.isNotEmpty && index == 0) {
                      return _CarouselCard(
                        title: 'Liked Songs',
                        subtitle:
                            '${liked.length} ${liked.length == 1 ? 'song' : 'songs'}',
                        isLikedCard: true,
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const LikedSongsScreen(),
                            ),
                          );
                        },
                      );
                    }
                    final plIdx = liked.isNotEmpty ? index - 1 : index;
                    final LocalPlaylist pl = playlists[plIdx];
                    return _CarouselCard(
                      title: pl.name,
                      subtitle:
                          'Playlist • ${pl.tracks.length} ${pl.tracks.length == 1 ? 'song' : 'songs'}',
                      imageUrl: pl.displayCoverUrl,
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                PlaylistScreen.local(localPlaylistId: pl.id),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ),
          ],
          const SliverToBoxAdapter(
            child: _SectionHeader(title: 'Jump back in'),
          ),
          SliverToBoxAdapter(
            child: SizedBox(
              height: 196,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: _quickMixes.length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (context, index) {
                  final (title, subtitle, color) = _quickMixes[index];
                  return PressScale(
                    onTap: () => onSearchQuery(title),
                    child: SizedBox(
                      width: 146,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 146,
                            height: 146,
                            decoration: BoxDecoration(
                              color: color,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            padding: const EdgeInsets.all(14),
                            alignment: Alignment.bottomLeft,
                            child: Text(
                              title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            subtitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 92)),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 22, 16, 12),
      child: Text(
        title,
        style: Theme.of(context).textTheme.headlineMedium,
      ),
    );
  }
}

class _QuickTileData {
  const _QuickTileData({
    required this.title,
    required this.onTap,
    this.imageUrl = '',
    this.isLikedTile = false,
  });

  final String title;
  final String imageUrl;
  final bool isLikedTile;
  final VoidCallback onTap;
}

class _QuickAccessTile extends StatelessWidget {
  const _QuickAccessTile({required this.data});

  final _QuickTileData data;

  @override
  Widget build(BuildContext context) {
    return PressScale(
      onTap: data.onTap,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.elevated,
          borderRadius: BorderRadius.circular(8),
        ),
        clipBehavior: Clip.antiAlias,
        child: Row(
          children: [
            SizedBox(
              width: 54,
              height: double.infinity,
              child: data.isLikedTile
                  ? Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            AppColors.likedGradientStart,
                            AppColors.likedGradientEnd,
                          ],
                        ),
                      ),
                      child: const Icon(
                        Icons.favorite_rounded,
                        color: AppColors.textPrimary,
                        size: 20,
                      ),
                    )
                  : (data.imageUrl.isNotEmpty
                      ? CachedNetworkImage(
                          imageUrl: data.imageUrl,
                          fit: BoxFit.cover,
                          placeholder: (_, _) =>
                              Container(color: AppColors.surface),
                          errorWidget: (_, _, _) =>
                              Container(color: AppColors.surface),
                        )
                      : Container(
                          color: AppColors.surface,
                          child: const Icon(
                            Icons.music_note_rounded,
                            color: AppColors.iconSubdued,
                            size: 20,
                          ),
                        )),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Text(
                  data.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w600,
                        fontSize: 12.5,
                      ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CarouselCard extends StatelessWidget {
  const _CarouselCard({
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.imageUrl = '',
    this.isLikedCard = false,
  });

  final String title;
  final String subtitle;
  final String imageUrl;
  final bool isLikedCard;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return PressScale(
      onTap: onTap,
      child: SizedBox(
        width: 146,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                width: 146,
                height: 146,
                child: isLikedCard
                    ? Container(
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              AppColors.likedGradientStart,
                              AppColors.likedGradientMid,
                              AppColors.likedGradientEnd,
                            ],
                          ),
                        ),
                        child: const Icon(
                          Icons.favorite_rounded,
                          color: AppColors.textPrimary,
                          size: 54,
                        ),
                      )
                    : (imageUrl.isNotEmpty
                        ? CachedNetworkImage(
                            imageUrl: imageUrl,
                            fit: BoxFit.cover,
                            placeholder: (_, _) =>
                                Container(color: AppColors.surface),
                            errorWidget: (_, _, _) =>
                                Container(color: AppColors.surface),
                          )
                        : Container(
                            color: AppColors.surface,
                            child: const Icon(
                              Icons.music_note_rounded,
                              color: AppColors.iconSubdued,
                              size: 44,
                            ),
                          )),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
                fontSize: 13.5,
              ),
            ),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodySmall?.copyWith(fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}
