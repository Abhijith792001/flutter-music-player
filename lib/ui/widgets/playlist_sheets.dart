import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spotify_app/data/music_source.dart';
import 'package:spotify_app/models/local_playlist.dart';
import 'package:spotify_app/models/track.dart';
import 'package:spotify_app/providers/downloads_provider.dart';
import 'package:spotify_app/providers/library_provider.dart';
import 'package:spotify_app/providers/liked_songs_provider.dart';
import 'package:spotify_app/providers/player_provider.dart';
import 'package:spotify_app/ui/theme/colors.dart';

/// Shows a dialog to create a new local playlist and returns it if created.
Future<LocalPlaylist?> showCreatePlaylistDialog(
  BuildContext context,
  WidgetRef ref,
) async {
  final controller = TextEditingController();
  final name = await showDialog<String>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        backgroundColor: AppColors.elevated,
        title: const Text('Give your playlist a name'),
        content: TextField(
          controller: controller,
          autofocus: true,
          style: const TextStyle(color: AppColors.textPrimary),
          decoration: const InputDecoration(
            hintText: 'My Playlist',
            hintStyle: TextStyle(color: AppColors.textSecondary),
            focusedBorder: UnderlineInputBorder(
              borderSide: BorderSide(color: AppColors.accentGreen),
            ),
          ),
          onSubmitted: (v) => Navigator.pop(dialogContext, v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text(
              'Cancel',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, controller.text),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.accentGreen,
              foregroundColor: AppColors.black,
              shape: const StadiumBorder(),
            ),
            child: const Text(
              'Create',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      );
    },
  );
  controller.dispose();
  if (name == null) return null;
  return ref.read(playlistsProvider.notifier).createPlaylist(name);
}

/// Shows a dialog to rename an existing local playlist.
Future<void> showRenamePlaylistDialog(
  BuildContext context,
  WidgetRef ref,
  LocalPlaylist playlist,
) async {
  final controller = TextEditingController(text: playlist.name);
  final name = await showDialog<String>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        backgroundColor: AppColors.elevated,
        title: const Text('Rename playlist'),
        content: TextField(
          controller: controller,
          autofocus: true,
          style: const TextStyle(color: AppColors.textPrimary),
          decoration: const InputDecoration(
            focusedBorder: UnderlineInputBorder(
              borderSide: BorderSide(color: AppColors.accentGreen),
            ),
          ),
          onSubmitted: (v) => Navigator.pop(dialogContext, v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text(
              'Cancel',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, controller.text),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.accentGreen,
              foregroundColor: AppColors.black,
              shape: const StadiumBorder(),
            ),
            child: const Text(
              'Save',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      );
    },
  );
  controller.dispose();
  if (name != null && name.trim().isNotEmpty) {
    await ref
        .read(playlistsProvider.notifier)
        .renamePlaylist(playlist.id, name.trim());
  }
}

/// Shows a dialog to import a public YouTube / YouTube Music playlist URL.
Future<LocalPlaylist?> showImportPlaylistDialog(
  BuildContext context,
  WidgetRef ref,
) async {
  final controller = TextEditingController();
  LocalPlaylist? imported;

  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) {
      bool loading = false;
      String? error;

      return StatefulBuilder(
        builder: (context, setState) {
          Future<void> submit() async {
            final url = controller.text.trim();
            if (url.isEmpty) {
              setState(() => error = 'Please paste a playlist URL.');
              return;
            }
            setState(() {
              loading = true;
              error = null;
            });
            try {
              imported = await ref
                  .read(playlistsProvider.notifier)
                  .importPublicPlaylist(url);
              if (dialogContext.mounted) {
                Navigator.pop(dialogContext);
              }
            } on MusicSourceException catch (e) {
              setState(() {
                loading = false;
                error = e.message;
              });
            } catch (_) {
              setState(() {
                loading = false;
                error = 'Could not import that playlist. Check the URL and try again.';
              });
            }
          }

          return AlertDialog(
            backgroundColor: AppColors.elevated,
            title: const Text('Import playlist by URL'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Paste a public YouTube or YouTube Music playlist link:',
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: controller,
                  enabled: !loading,
                  style: const TextStyle(color: AppColors.textPrimary),
                  decoration: const InputDecoration(
                    hintText: 'https://music.youtube.com/playlist?list=...',
                    hintStyle: TextStyle(color: AppColors.textSecondary),
                    focusedBorder: UnderlineInputBorder(
                      borderSide: BorderSide(color: AppColors.accentGreen),
                    ),
                  ),
                ),
                if (error != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    error!,
                    style: const TextStyle(color: AppColors.error, fontSize: 12),
                  ),
                ],
                if (loading) ...[
                  const SizedBox(height: 16),
                  const Center(
                    child: CircularProgressIndicator(
                      color: AppColors.accentGreen,
                    ),
                  ),
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed: loading ? null : () => Navigator.pop(dialogContext),
                child: const Text(
                  'Cancel',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ),
              ElevatedButton(
                onPressed: loading ? null : submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.accentGreen,
                  foregroundColor: AppColors.black,
                  shape: const StadiumBorder(),
                ),
                child: const Text(
                  'Import',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          );
        },
      );
    },
  );

  controller.dispose();
  return imported;
}

/// Bottom sheet allowing the user to pick a playlist (or create one) to add [track].
Future<void> showAddToPlaylistSheet(
  BuildContext context,
  WidgetRef ref,
  Track track,
) async {
  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (sheetContext) {
      return Consumer(
        builder: (context, ref, _) {
          final playlists = ref.watch(playlistsProvider);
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
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 14),
                  child: Text(
                    'Add to playlist',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                ListTile(
                  leading: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppColors.elevated,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: const Icon(
                      Icons.add_rounded,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  title: const Text('New playlist'),
                  onTap: () async {
                    final created =
                        await showCreatePlaylistDialog(sheetContext, ref);
                    if (created != null) {
                      await ref
                          .read(playlistsProvider.notifier)
                          .addTrack(created.id, track);
                      if (sheetContext.mounted) {
                        Navigator.pop(sheetContext);
                      }
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Added to "${created.name}"'),
                            backgroundColor: AppColors.elevated,
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                      }
                    }
                  },
                ),
                if (playlists.isNotEmpty) const Divider(height: 1),
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: playlists.length,
                    itemBuilder: (_, index) {
                      final pl = playlists[index];
                      final alreadyIn =
                          pl.tracks.any((t) => t.id == track.id);
                      return ListTile(
                        leading: ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: SizedBox(
                            width: 44,
                            height: 44,
                            child: pl.displayCoverUrl.isNotEmpty
                                ? CachedNetworkImage(
                                    imageUrl: pl.displayCoverUrl,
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
                        title: Text(
                          pl.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          '${pl.tracks.length} ${pl.tracks.length == 1 ? 'song' : 'songs'}',
                          style: const TextStyle(color: AppColors.textSecondary),
                        ),
                        trailing: alreadyIn
                            ? const Icon(
                                Icons.check_circle_rounded,
                                color: AppColors.accentGreen,
                              )
                            : null,
                        onTap: () async {
                          final added = await ref
                              .read(playlistsProvider.notifier)
                              .addTrack(pl.id, track);
                          if (sheetContext.mounted) {
                            Navigator.pop(sheetContext);
                          }
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  added
                                      ? 'Added to "${pl.name}"'
                                      : 'Already in "${pl.name}"',
                                ),
                                backgroundColor: AppColors.elevated,
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                          }
                        },
                      );
                    },
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ),
          );
        },
      );
    },
  );
}

/// Standard Spotify-style track options sheet (Like, Add to playlist, Remove).
Future<void> showTrackOptionsSheet(
  BuildContext context,
  WidgetRef ref,
  Track track, {
  String? localPlaylistId,
}) async {
  final isLiked = ref.read(isTrackLikedProvider(track.id));
  final isDownloaded = ref.read(isTrackDownloadedProvider(track.id));
  final isDownloading = ref.read(trackDownloadProgressProvider(track.id)) != null;
  await showModalBottomSheet<void>(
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
                Icons.playlist_play_rounded,
                color: AppColors.textPrimary,
              ),
              title: const Text('Play next'),
              onTap: () async {
                Navigator.pop(sheetContext);
                await ref.read(playerProvider.notifier).playNext(track);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Playing "${track.title}" next'),
                      backgroundColor: AppColors.elevated,
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                }
              },
            ),
            ListTile(
              leading: const Icon(
                Icons.add_to_queue_rounded,
                color: AppColors.textPrimary,
              ),
              title: const Text('Add to queue'),
              onTap: () async {
                Navigator.pop(sheetContext);
                await ref.read(playerProvider.notifier).addToQueue(track);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Added "${track.title}" to queue'),
                      backgroundColor: AppColors.elevated,
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                }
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
                  : () async {
                      Navigator.pop(sheetContext);
                      final notifier = ref.read(downloadsProvider.notifier);
                      if (isDownloaded) {
                        await notifier.removeDownload(track.id);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Removed from Downloads'),
                              backgroundColor: AppColors.elevated,
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        }
                      } else {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Downloading "${track.title}"...'),
                              backgroundColor: AppColors.elevated,
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        }
                        final ok = await notifier.downloadTrack(track);
                        if (context.mounted) {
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
            if (localPlaylistId != null)
              ListTile(
                leading: const Icon(
                  Icons.remove_circle_outline_rounded,
                  color: AppColors.textPrimary,
                ),
                title: const Text('Remove from this playlist'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  ref
                      .read(playlistsProvider.notifier)
                      .removeTrack(localPlaylistId, track.id);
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
