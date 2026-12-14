import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spotify_app/models/local_playlist.dart';
import 'package:spotify_app/providers/downloads_provider.dart';
import 'package:spotify_app/providers/library_provider.dart';
import 'package:spotify_app/providers/liked_songs_provider.dart';
import 'package:spotify_app/ui/screens/downloads_screen.dart';
import 'package:spotify_app/ui/screens/liked_songs_screen.dart';
import 'package:spotify_app/ui/screens/playlist_screen.dart';
import 'package:spotify_app/ui/theme/colors.dart';
import 'package:spotify_app/ui/widgets/playlist_sheets.dart';
import 'package:spotify_app/ui/widgets/press_scale.dart';
import 'package:spotify_app/ui/widgets/profile_avatar.dart';

enum _LibraryFilter { all, playlists, downloads }

enum _LibrarySort { recents, alphabetical }

/// Your Library tab featuring filter chips, sort + grid/list toggle,
/// pinned Liked Songs, and local/imported playlists CRUD.
class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  _LibraryFilter _filter = _LibraryFilter.all;
  _LibrarySort _sort = _LibrarySort.recents;
  bool _isGrid = false;

  void _openCreateOrImportSheet() {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          top: false,
          maintainBottomViewPadding: true,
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
              ListTile(
                leading: const Icon(
                  Icons.playlist_add_rounded,
                  color: AppColors.textPrimary,
                ),
                title: const Text('Playlist'),
                subtitle: const Text(
                  'Create a new local playlist',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
                onTap: () async {
                  Navigator.pop(sheetContext);
                  final created = await showCreatePlaylistDialog(context, ref);
                  if (created != null && mounted) {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            PlaylistScreen.local(localPlaylistId: created.id),
                      ),
                    );
                  }
                },
              ),
              ListTile(
                leading: const Icon(
                  Icons.link_rounded,
                  color: AppColors.textPrimary,
                ),
                title: const Text('Import public YouTube Music playlist'),
                subtitle: const Text(
                  'Paste a playlist URL to save locally',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
                onTap: () async {
                  Navigator.pop(sheetContext);
                  final imported = await showImportPlaylistDialog(context, ref);
                  if (imported != null && mounted) {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            PlaylistScreen.local(localPlaylistId: imported.id),
                      ),
                    );
                  }
                },
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final likedCount = ref.watch(likedSongsProvider).length;
    final downloadsState = ref.watch(downloadsProvider);
    final downloadsCount = downloadsState.entries.length;
    final rawPlaylists = ref.watch(playlistsProvider);
    final playlists = List<LocalPlaylist>.of(rawPlaylists);
    if (_sort == _LibrarySort.alphabetical) {
      playlists.sort(
        (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      );
    }

    final textTheme = Theme.of(context).textTheme;
    final likedCountText =
        'Playlist • $likedCount ${likedCount == 1 ? 'song' : 'songs'}';
    final activeDlCount = downloadsState.activeDownloads.length;
    final downloadsSubtitle = activeDlCount > 0
        ? 'Downloading $activeDlCount • $downloadsCount saved'
        : downloadsCount == 0
            ? 'Offline • 0 songs'
            : 'Offline • $downloadsCount ${downloadsCount == 1 ? 'song' : 'songs'} • ${downloadsState.formattedTotalSize}';

    return SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 8, 8),
            child: Row(
              children: [
                const ProfileAvatarButton(size: 34),
                const SizedBox(width: 12),
                Expanded(
                  child: Text('Your Library', style: textTheme.headlineMedium),
                ),
                IconButton(
                  tooltip: 'Create or import playlist',
                  onPressed: _openCreateOrImportSheet,
                  icon: const Icon(
                    Icons.add_rounded,
                    color: AppColors.textPrimary,
                    size: 28,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Row(
              children: [
                _FilterChip(
                  label: 'All',
                  selected: _filter == _LibraryFilter.all,
                  onTap: () => setState(() => _filter = _LibraryFilter.all),
                ),
                const SizedBox(width: 8),
                _FilterChip(
                  label: 'Playlists',
                  selected: _filter == _LibraryFilter.playlists,
                  onTap: () =>
                      setState(() => _filter = _LibraryFilter.playlists),
                ),
                const SizedBox(width: 8),
                _FilterChip(
                  label: 'Downloads',
                  selected: _filter == _LibraryFilter.downloads,
                  onTap: () =>
                      setState(() => _filter = _LibraryFilter.downloads),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 8, 4),
            child: Row(
              children: [
                GestureDetector(
                  onTap: () {
                    setState(() {
                      _sort = _sort == _LibrarySort.recents
                          ? _LibrarySort.alphabetical
                          : _LibrarySort.recents;
                    });
                  },
                  child: Row(
                    children: [
                      const Icon(
                        Icons.swap_vert_rounded,
                        size: 18,
                        color: AppColors.textSecondary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _sort == _LibrarySort.recents
                            ? 'Recents'
                            : 'Alphabetical',
                        style: textTheme.bodySmall?.copyWith(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                IconButton(
                  tooltip: _isGrid ? 'List view' : 'Grid view',
                  onPressed: () => setState(() => _isGrid = !_isGrid),
                  icon: Icon(
                    _isGrid
                        ? Icons.view_list_rounded
                        : Icons.grid_view_rounded,
                    color: AppColors.textSecondary,
                    size: 20,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _isGrid
                ? _buildGrid(
                    context,
                    likedCountText,
                    downloadsSubtitle,
                    playlists,
                  )
                : _buildList(
                    context,
                    likedCountText,
                    downloadsSubtitle,
                    playlists,
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildList(
    BuildContext context,
    String likedCountText,
    String downloadsSubtitle,
    List<LocalPlaylist> playlists,
  ) {
    final showLiked = _filter == _LibraryFilter.all;
    final showDownloads =
        _filter == _LibraryFilter.all || _filter == _LibraryFilter.downloads;
    final visiblePlaylists = _filter == _LibraryFilter.downloads
        ? const <LocalPlaylist>[]
        : playlists;

    final items = <Widget>[
      if (showLiked) _LikedSongsListTile(subtitle: likedCountText),
      if (showDownloads) _DownloadsListTile(subtitle: downloadsSubtitle),
      for (final pl in visiblePlaylists) _PlaylistListTile(playlist: pl),
      if (_filter != _LibraryFilter.downloads)
        _AddPlaylistTile(onTap: _openCreateOrImportSheet),
    ];

    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 92),
      itemCount: items.length,
      itemBuilder: (_, index) => items[index],
    );
  }

  Widget _buildGrid(
    BuildContext context,
    String likedCountText,
    String downloadsSubtitle,
    List<LocalPlaylist> playlists,
  ) {
    final showLiked = _filter == _LibraryFilter.all;
    final showDownloads =
        _filter == _LibraryFilter.all || _filter == _LibraryFilter.downloads;
    final visiblePlaylists = _filter == _LibraryFilter.downloads
        ? const <LocalPlaylist>[]
        : playlists;

    final items = <Widget>[
      if (showLiked) _LikedSongsGridTile(subtitle: likedCountText),
      if (showDownloads) _DownloadsGridTile(subtitle: downloadsSubtitle),
      for (final pl in visiblePlaylists) _PlaylistGridTile(playlist: pl),
      if (_filter != _LibraryFilter.downloads)
        _AddPlaylistGridTile(onTap: _openCreateOrImportSheet),
    ];

    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 92),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 16,
        crossAxisSpacing: 14,
        childAspectRatio: 0.78,
      ),
      itemCount: items.length,
      itemBuilder: (_, index) => items[index],
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? AppColors.accentGreen : AppColors.elevated,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? AppColors.black : AppColors.textPrimary,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _LikedSongsListTile extends StatelessWidget {
  const _LikedSongsListTile({required this.subtitle});
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return PressScale(
      scaleFactor: 0.985,
      child: InkWell(
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const LikedSongsScreen()),
          );
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(4),
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      AppColors.likedGradientStart,
                      AppColors.likedGradientMid,
                      AppColors.likedGradientEnd,
                    ],
                  ),
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.favorite_rounded,
                  color: AppColors.textPrimary,
                  size: 26,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Liked Songs',
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        const Icon(
                          Icons.push_pin_rounded,
                          size: 13,
                          color: AppColors.accentGreen,
                        ),
                        const SizedBox(width: 4),
                        Text(subtitle, style: textTheme.bodySmall),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlaylistListTile extends StatelessWidget {
  const _PlaylistListTile({required this.playlist});
  final LocalPlaylist playlist;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final count = playlist.tracks.length;
    return PressScale(
      scaleFactor: 0.985,
      child: InkWell(
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) =>
                  PlaylistScreen.local(localPlaylistId: playlist.id),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: SizedBox(
                  width: 60,
                  height: 60,
                  child: playlist.displayCoverUrl.isNotEmpty
                      ? CachedNetworkImage(
                          imageUrl: playlist.displayCoverUrl,
                          fit: BoxFit.cover,
                        )
                      : Container(
                          color: AppColors.elevated,
                          child: const Icon(
                            Icons.music_note_rounded,
                            color: AppColors.iconSubdued,
                            size: 26,
                          ),
                        ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      playlist.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Playlist • $count ${count == 1 ? 'song' : 'songs'}',
                      style: textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AddPlaylistTile extends StatelessWidget {
  const _AddPlaylistTile({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                color: AppColors.elevated,
                borderRadius: BorderRadius.circular(4),
              ),
              child: const Icon(
                Icons.add_rounded,
                color: AppColors.iconSubdued,
                size: 30,
              ),
            ),
            const SizedBox(width: 14),
            Text(
              'Add or import playlist',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: AppColors.textSecondary,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LikedSongsGridTile extends StatelessWidget {
  const _LikedSongsGridTile({required this.subtitle});
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return PressScale(
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const LikedSongsScreen()),
        );
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                gradient: const LinearGradient(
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
                size: 48,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Liked Songs',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
          ),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _PlaylistGridTile extends StatelessWidget {
  const _PlaylistGridTile({required this.playlist});
  final LocalPlaylist playlist;

  @override
  Widget build(BuildContext context) {
    final count = playlist.tracks.length;
    return PressScale(
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => PlaylistScreen.local(localPlaylistId: playlist.id),
          ),
        );
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                width: double.infinity,
                child: playlist.displayCoverUrl.isNotEmpty
                    ? CachedNetworkImage(
                        imageUrl: playlist.displayCoverUrl,
                        fit: BoxFit.cover,
                      )
                    : Container(
                        color: AppColors.elevated,
                        child: const Icon(
                          Icons.music_note_rounded,
                          color: AppColors.iconSubdued,
                          size: 44,
                        ),
                      ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            playlist.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
          ),
          Text(
            'Playlist • $count ${count == 1 ? 'song' : 'songs'}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _AddPlaylistGridTile extends StatelessWidget {
  const _AddPlaylistGridTile({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressScale(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: AppColors.elevated,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(
                Icons.add_rounded,
                color: AppColors.iconSubdued,
                size: 44,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Add playlist',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: AppColors.textSecondary,
                ),
          ),
          const Text('', style: TextStyle(fontSize: 12)),
        ],
      ),
    );
  }
}

class _DownloadsListTile extends StatelessWidget {
  const _DownloadsListTile({required this.subtitle});
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return PressScale(
      scaleFactor: 0.985,
      child: InkWell(
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const DownloadsScreen()),
          );
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(4),
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFF1DB954),
                      Color(0xFF116939),
                    ],
                  ),
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.download_done_rounded,
                  color: AppColors.black,
                  size: 26,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Downloads',
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        const Icon(
                          Icons.offline_pin_rounded,
                          size: 13,
                          color: AppColors.accentGreen,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DownloadsGridTile extends StatelessWidget {
  const _DownloadsGridTile({required this.subtitle});
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return PressScale(
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const DownloadsScreen()),
        );
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFF1DB954),
                    Color(0xFF116939),
                  ],
                ),
              ),
              child: const Icon(
                Icons.download_done_rounded,
                color: AppColors.black,
                size: 48,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Downloads',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
          ),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
