import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spotify_app/data/music_source.dart';
import 'package:spotify_app/providers/music_source_provider.dart';
import 'package:spotify_app/providers/player_provider.dart';
import 'package:spotify_app/ui/screens/playlist_screen.dart';
import 'package:spotify_app/ui/theme/colors.dart';
import 'package:spotify_app/ui/widgets/mini_player.dart';
import 'package:spotify_app/ui/widgets/playlist_sheets.dart';
import 'package:spotify_app/ui/widgets/press_scale.dart';
import 'package:spotify_app/ui/widgets/shimmer_track_list.dart';
import 'package:spotify_app/ui/widgets/track_tile.dart';

/// Artist detail screen showing round avatar, top tracks, and albums/playlists.
class ArtistScreen extends ConsumerStatefulWidget {
  const ArtistScreen({super.key, required this.artist});

  final CatalogArtist artist;

  @override
  ConsumerState<ArtistScreen> createState() => _ArtistScreenState();
}

class _ArtistScreenState extends ConsumerState<ArtistScreen> {
  ArtistDetailsResult? _details;
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final result = await ref
          .read(musicSourceProvider)
          .fetchArtistDetails(widget.artist.url);
      if (!mounted) return;
      setState(() {
        _details = result;
        _isLoading = false;
      });
    } on MusicSourceException catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = 'Could not load artist details.';
      });
    }
  }

  String _formatSubscribers(int? count) {
    if (count == null || count <= 0) return '';
    if (count >= 1000000) {
      return '${(count / 1000000).toStringAsFixed(1)}M monthly listeners';
    }
    if (count >= 1000) {
      return '${(count / 1000).toStringAsFixed(1)}K subscribers';
    }
    return '$count subscribers';
  }

  @override
  Widget build(BuildContext context) {
    final name = _details?.name ?? widget.artist.name;
    final avatarUrl = (_details?.avatarUrl.isNotEmpty == true)
        ? _details!.avatarUrl
        : widget.artist.thumbnailUrl;
    final tracks = _details?.topTracks ?? const [];
    final albums = _details?.albums ?? const [];
    final subsLabel =
        _formatSubscribers(_details?.subscriberCount ?? widget.artist.subscriberCount);

    final playerState = ref.watch(playerProvider);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          CustomScrollView(
            slivers: [
              SliverAppBar(
                expandedHeight: 240,
                pinned: true,
                backgroundColor: AppColors.surface,
                flexibleSpace: FlexibleSpaceBar(
                  title: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleLarge?.copyWith(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  background: Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [AppColors.elevated, AppColors.background],
                      ),
                    ),
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 24),
                        child: ClipOval(
                          child: SizedBox(
                            width: 132,
                            height: 132,
                            child: avatarUrl.isNotEmpty
                                ? CachedNetworkImage(
                                    imageUrl: avatarUrl,
                                    fit: BoxFit.cover,
                                  )
                                : Container(
                                    color: AppColors.surface,
                                    child: const Icon(
                                      Icons.person_rounded,
                                      size: 56,
                                      color: AppColors.iconSubdued,
                                    ),
                                  ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (subsLabel.isNotEmpty || tracks.isNotEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            subsLabel,
                            style: textTheme.bodySmall,
                          ),
                        ),
                        if (tracks.isNotEmpty)
                          PressScale(
                            scaleFactor: 0.92,
                            onTap: () {
                              ref.read(playerProvider.notifier).playFromList(
                                    tracks,
                                    0,
                                    sourceLabel: name,
                                  );
                            },
                            child: Container(
                              width: 50,
                              height: 50,
                              decoration: const BoxDecoration(
                                color: AppColors.accentGreen,
                                shape: BoxShape.circle,
                              ),
                              alignment: Alignment.center,
                              child: const Icon(
                                Icons.play_arrow_rounded,
                                color: AppColors.black,
                                size: 30,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              if (_isLoading)
                const SliverFillRemaining(
                  child: ShimmerTrackList(itemCount: 6),
                )
              else if (_error != null)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_error!, style: textTheme.bodySmall),
                        const SizedBox(height: 12),
                        ElevatedButton(
                          onPressed: _load,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.textPrimary,
                            foregroundColor: AppColors.black,
                            shape: const StadiumBorder(),
                          ),
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                )
              else ...[
                if (tracks.isNotEmpty) ...[
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
                      child: Text(
                        'Popular',
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  SliverList.builder(
                    itemCount: tracks.length > 10 ? 10 : tracks.length,
                    itemBuilder: (context, index) {
                      final track = tracks[index];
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
                                tracks,
                                index,
                                sourceLabel: name,
                              );
                        },
                        onMore: () =>
                            showTrackOptionsSheet(context, ref, track),
                      );
                    },
                  ),
                ],
                if (albums.isNotEmpty) ...[
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
                      child: Text(
                        'Discography',
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: 196,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: albums.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 12),
                        itemBuilder: (context, index) {
                          final album = albums[index];
                          return PressScale(
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) =>
                                      PlaylistScreen.remote(playlist: album),
                                ),
                              );
                            },
                            child: SizedBox(
                              width: 140,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: SizedBox(
                                      width: 140,
                                      height: 140,
                                      child: album.thumbnailUrl.isNotEmpty
                                          ? CachedNetworkImage(
                                              imageUrl: album.thumbnailUrl,
                                              fit: BoxFit.cover,
                                            )
                                          : Container(color: AppColors.elevated),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    album.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.bodySmall?.copyWith(
                                      color: AppColors.textPrimary,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ],
                const SliverToBoxAdapter(child: SizedBox(height: 92)),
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
