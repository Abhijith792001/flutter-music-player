import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spotify_app/data/music_source.dart';
import 'package:spotify_app/models/local_playlist.dart';
import 'package:spotify_app/models/track.dart';
import 'package:spotify_app/providers/downloads_provider.dart';
import 'package:spotify_app/providers/library_provider.dart';
import 'package:spotify_app/providers/liked_songs_provider.dart';
import 'package:spotify_app/providers/music_source_provider.dart';
import 'package:spotify_app/providers/player_provider.dart';
import 'package:spotify_app/ui/theme/colors.dart';
import 'package:spotify_app/ui/widgets/mini_player.dart';
import 'package:spotify_app/ui/widgets/playlist_sheets.dart';
import 'package:spotify_app/ui/widgets/press_scale.dart';
import 'package:spotify_app/ui/widgets/shimmer_track_list.dart';
import 'package:spotify_app/ui/widgets/track_tile.dart';

/// Displays either a live local playlist or a fetched remote playlist/album.
class PlaylistScreen extends ConsumerStatefulWidget {
  const PlaylistScreen.local({
    super.key,
    required this.localPlaylistId,
  }) : remotePlaylist = null;

  const PlaylistScreen.remote({
    super.key,
    required CatalogPlaylist playlist,
  })  : remotePlaylist = playlist,
        localPlaylistId = null;

  final String? localPlaylistId;
  final CatalogPlaylist? remotePlaylist;

  @override
  ConsumerState<PlaylistScreen> createState() => _PlaylistScreenState();
}

class _PlaylistScreenState extends ConsumerState<PlaylistScreen> {
  PlaylistDetailsResult? _remoteDetails;
  bool _isLoading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.remotePlaylist != null) {
      _loadRemote();
    }
  }

  Future<void> _loadRemote() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final details = await ref
          .read(musicSourceProvider)
          .fetchPlaylistDetails(widget.remotePlaylist!.url);
      if (!mounted) return;
      setState(() {
        _remoteDetails = details;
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
        _error = 'Failed to load playlist.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final LocalPlaylist? localPlaylist = widget.localPlaylistId != null
        ? ref.watch(playlistsProvider).cast<LocalPlaylist?>().firstWhere(
              (p) => p?.id == widget.localPlaylistId,
              orElse: () => null,
            )
        : null;

    if (widget.localPlaylistId != null && localPlaylist == null) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(),
        body: const Center(child: Text('Playlist not found.')),
      );
    }

    final title = localPlaylist?.name ??
        _remoteDetails?.title ??
        widget.remotePlaylist?.title ??
        'Playlist';
    final subtitle = localPlaylist != null
        ? '${localPlaylist.tracks.length} ${localPlaylist.tracks.length == 1 ? 'song' : 'songs'}'
        : (_remoteDetails?.author ??
            widget.remotePlaylist?.artistOrAuthor ??
            'YouTube Music');
    final coverUrl = localPlaylist?.displayCoverUrl ??
        _remoteDetails?.thumbnailUrl ??
        widget.remotePlaylist?.thumbnailUrl ??
        '';
    final tracks = localPlaylist?.tracks ?? _remoteDetails?.tracks ?? const [];

    final playerState = ref.watch(playerProvider);
    final isPlayingThis = playerState.isPlaying &&
        playerState.sourceLabel == title &&
        tracks.any((t) => t.id == playerState.currentTrack?.id);

    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          CustomScrollView(
            slivers: [
              SliverAppBar(
                expandedHeight: 280,
                pinned: true,
                backgroundColor: AppColors.surface,
                actions: [
                  if (localPlaylist != null)
                    PopupMenuButton<String>(
                      color: AppColors.elevated,
                      onSelected: (value) async {
                        if (value == 'rename') {
                          await showRenamePlaylistDialog(
                              context, ref, localPlaylist);
                        } else if (value == 'delete') {
                          await ref
                              .read(playlistsProvider.notifier)
                              .deletePlaylist(localPlaylist.id);
                          if (context.mounted) Navigator.pop(context);
                        }
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'rename', child: Text('Rename')),
                        PopupMenuItem(
                          value: 'delete',
                          child: Text(
                            'Delete playlist',
                            style: TextStyle(color: AppColors.error),
                          ),
                        ),
                      ],
                    ),
                ],
                flexibleSpace: FlexibleSpaceBar(
                  background: Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          AppColors.elevated,
                          AppColors.background,
                        ],
                      ),
                    ),
                    child: SafeArea(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(24, 42, 24, 16),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              width: 156,
                              height: 156,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(8),
                                boxShadow: [
                                  BoxShadow(
                                    color:
                                        AppColors.black.withValues(alpha: 0.45),
                                    blurRadius: 24,
                                    offset: const Offset(0, 10),
                                  ),
                                ],
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: coverUrl.isNotEmpty
                                  ? CachedNetworkImage(
                                      imageUrl: coverUrl,
                                      fit: BoxFit.cover,
                                    )
                                  : Container(
                                      color: AppColors.surface,
                                      child: const Icon(
                                        Icons.music_note_rounded,
                                        size: 56,
                                        color: AppColors.iconSubdued,
                                      ),
                                    ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: textTheme.headlineMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: textTheme.bodySmall,
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          if (widget.remotePlaylist != null &&
                              tracks.isNotEmpty)
                            IconButton(
                              tooltip: 'Save to Your Library',
                              onPressed: () async {
                                final saved = await ref
                                    .read(playlistsRepositoryProvider)
                                    .create(
                                      name: title,
                                      tracks: tracks,
                                      sourceUrl: widget.remotePlaylist!.url,
                                      coverUrl: coverUrl,
                                    );
                                ref.invalidate(playlistsProvider);
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'Saved "${saved.name}" to Your Library',
                                      ),
                                      backgroundColor: AppColors.elevated,
                                      behavior: SnackBarBehavior.floating,
                                    ),
                                  );
                                }
                              },
                              icon: const Icon(
                                Icons.library_add_outlined,
                                color: AppColors.textPrimary,
                              ),
                            )
                          else if (localPlaylist != null && tracks.isNotEmpty)
                            IconButton(
                              tooltip: 'Like all',
                              onPressed: () {
                                for (final t in tracks) {
                                  if (!ref.read(isTrackLikedProvider(t.id))) {
                                    ref
                                        .read(likedSongsProvider.notifier)
                                        .toggleLike(t);
                                  }
                                }
                              },
                              icon: const Icon(
                                Icons.favorite_border_rounded,
                                color: AppColors.iconSubdued,
                              ),
                            ),
                          if (tracks.isNotEmpty)
                            Builder(
                              builder: (context) {
                                final downloads = ref.watch(downloadsProvider);
                                final allSaved = tracks
                                    .every((t) => downloads.isDownloaded(t.id));
                                return IconButton(
                                  tooltip: allSaved
                                      ? 'All songs downloaded'
                                      : 'Download playlist',
                                  onPressed: allSaved
                                      ? null
                                      : () async {
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                'Downloading "$title"...',
                                              ),
                                              backgroundColor:
                                                  AppColors.elevated,
                                              behavior:
                                                  SnackBarBehavior.floating,
                                            ),
                                          );
                                          await ref
                                              .read(downloadsProvider.notifier)
                                              .downloadTracks(tracks);
                                        },
                                  icon: Icon(
                                    allSaved
                                        ? Icons.download_done_rounded
                                        : Icons.download_for_offline_outlined,
                                    color: allSaved
                                        ? AppColors.accentGreen
                                        : AppColors.iconSubdued,
                                  ),
                                );
                              },
                            ),
                          const Spacer(),
                          if (tracks.isNotEmpty) ...[
                            IconButton(
                              tooltip: 'Shuffle',
                              onPressed: () {
                                final notifier =
                                    ref.read(playerProvider.notifier);
                                if (!playerState.shuffleEnabled) {
                                  notifier.toggleShuffle();
                                }
                                notifier.playFromList(
                                  tracks,
                                  0,
                                  sourceLabel: title,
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
                            const SizedBox(width: 8),
                            PressScale(
                              scaleFactor: 0.92,
                              onTap: () {
                                final notifier =
                                    ref.read(playerProvider.notifier);
                                if (isPlayingThis) {
                                  notifier.togglePlayPause();
                                } else {
                                  notifier.playFromList(
                                    tracks,
                                    0,
                                    sourceLabel: title,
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
                                  isPlayingThis
                                      ? Icons.pause_rounded
                                      : Icons.play_arrow_rounded,
                                  color: AppColors.black,
                                  size: 32,
                                ),
                              ),
                            ),
                          ],
                        ],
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
                          onPressed: _loadRemote,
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
              else if (tracks.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 32),
                      child: Text(
                        'No songs in this playlist yet. Tap the 3-dot menu on any song to add it here.',
                        textAlign: TextAlign.center,
                        style: textTheme.bodySmall,
                      ),
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.only(bottom: 92),
                  sliver: SliverList.builder(
                    itemCount: tracks.length,
                    itemBuilder: (context, index) {
                      final Track track = tracks[index];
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
                                sourceLabel: title,
                              );
                        },
                        onMore: () => showTrackOptionsSheet(
                          context,
                          ref,
                          track,
                          localPlaylistId: localPlaylist?.id,
                        ),
                      );
                    },
                  ),
                ),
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
