import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spotify_app/config.dart';
import 'package:spotify_app/providers/library_provider.dart';
import 'package:spotify_app/providers/liked_songs_provider.dart';
import 'package:spotify_app/providers/profile_provider.dart';
import 'package:spotify_app/ui/screens/liked_songs_screen.dart';
import 'package:spotify_app/ui/theme/colors.dart';
import 'package:spotify_app/ui/widgets/mini_player.dart';
import 'package:spotify_app/ui/widgets/press_scale.dart';

/// Personal Profile & Settings screen matching Spotify Android's profile view.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  Future<void> _showEditNameDialog(
    BuildContext context,
    WidgetRef ref,
    UserProfileState profile,
  ) async {
    final nameController = TextEditingController(text: profile.displayName);

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.elevated,
          title: const Text('Edit name'),
          content: TextField(
            controller: nameController,
            autofocus: true,
            style: const TextStyle(color: AppColors.textPrimary),
            decoration: const InputDecoration(
              hintText: 'Your name',
              hintStyle: TextStyle(color: AppColors.textSecondary),
              focusedBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: AppColors.accentGreen),
              ),
            ),
            onSubmitted: (_) async {
              await ref
                  .read(profileProvider.notifier)
                  .updateDisplayName(nameController.text);
              if (dialogContext.mounted) {
                Navigator.pop(dialogContext);
              }
            },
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
              onPressed: () async {
                await ref
                    .read(profileProvider.notifier)
                    .updateDisplayName(nameController.text);
                if (dialogContext.mounted) {
                  Navigator.pop(dialogContext);
                }
              },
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

    nameController.dispose();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider);
    final likedCount = ref.watch(likedSongsProvider).length;
    final playlistsCount = ref.watch(playlistsProvider).length;
    final recentsCount = ref.watch(recentsProvider).length;
    final historyCount = ref.watch(searchHistoryProvider).length;

    final headerTint =
        Color.lerp(AppColors.accentGreen, AppColors.background, 0.6) ??
            AppColors.elevated;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          CustomScrollView(
            slivers: [
              SliverAppBar(
                expandedHeight: 230,
                pinned: true,
                backgroundColor: AppColors.surface,
                flexibleSpace: FlexibleSpaceBar(
                  background: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [headerTint, AppColors.background],
                      ),
                    ),
                    child: SafeArea(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 44, 20, 12),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Container(
                              width: 92,
                              height: 92,
                              decoration: BoxDecoration(
                                color: AppColors.accentGreen,
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color:
                                        AppColors.black.withValues(alpha: 0.35),
                                    blurRadius: 16,
                                    offset: const Offset(0, 6),
                                  ),
                                ],
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                profile.initial,
                                style: const TextStyle(
                                  color: AppColors.black,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 40,
                                ),
                              ),
                            ),
                            const SizedBox(width: 18),
                            Expanded(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    profile.displayName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.headlineLarge?.copyWith(
                                      fontSize: 26,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  PressScale(
                                    onTap: () => _showEditNameDialog(
                                      context,
                                      ref,
                                      profile,
                                    ),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 16,
                                        vertical: 7,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.elevated,
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: const Text(
                                        'Edit',
                                        style: TextStyle(
                                          color: AppColors.textPrimary,
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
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
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                  child: Row(
                    children: [
                      _StatCard(
                        value: '$playlistsCount',
                        label: playlistsCount == 1 ? 'Playlist' : 'Playlists',
                      ),
                      const SizedBox(width: 10),
                      _StatCard(
                        value: '$likedCount',
                        label: 'Liked',
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const LikedSongsScreen(),
                            ),
                          );
                        },
                      ),
                      const SizedBox(width: 10),
                      _StatCard(
                        value: '$recentsCount',
                        label: 'Recent',
                      ),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: Text(
                    'Account & Playback',
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              SliverList(
                delegate: SliverChildListDelegate([
                  ListTile(
                    leading: const Icon(
                      Icons.verified_rounded,
                      color: AppColors.accentGreen,
                    ),
                    title: Text(profile.planLabel),
                    subtitle: Text(
                      'Your plan • Validity: ${profile.validityLabel}',
                      style: const TextStyle(color: AppColors.textSecondary),
                    ),
                  ),
                  const ListTile(
                    leading: Icon(
                      Icons.graphic_eq_rounded,
                      color: AppColors.accentGreen,
                    ),
                    title: Text('Audio quality'),
                    subtitle: Text(
                      'Streaming highest available bitrate',
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  ),
                  ListTile(
                    leading: const Icon(
                      Icons.history_rounded,
                      color: AppColors.textPrimary,
                    ),
                    title: const Text('Clear search history'),
                    subtitle: Text(
                      '$historyCount saved ${historyCount == 1 ? 'query' : 'queries'}',
                      style: const TextStyle(color: AppColors.textSecondary),
                    ),
                    onTap: historyCount == 0
                        ? null
                        : () async {
                            await ref
                                .read(searchHistoryProvider.notifier)
                                .clear();
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Search history cleared'),
                                  backgroundColor: AppColors.elevated,
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                            }
                          },
                  ),
                  ListTile(
                    leading: const Icon(
                      Icons.delete_sweep_outlined,
                      color: AppColors.textPrimary,
                    ),
                    title: const Text('Clear recently played'),
                    subtitle: Text(
                      '$recentsCount recent ${recentsCount == 1 ? 'track' : 'tracks'}',
                      style: const TextStyle(color: AppColors.textSecondary),
                    ),
                    onTap: recentsCount == 0
                        ? null
                        : () async {
                            await ref.read(recentsProvider.notifier).clear();
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Recently played cleared'),
                                  backgroundColor: AppColors.elevated,
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                            }
                          },
                  ),
                  const Divider(height: 24),
                  const ListTile(
                    leading: Icon(
                      Icons.info_outline_rounded,
                      color: AppColors.iconSubdued,
                    ),
                    title: Text('$kAppName • Personal Edition'),
                    subtitle: Text(
                      'Version 1.0.0 • Private on-device library',
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.fromLTRB(16, 12, 16, 112),
                    child: Center(
                      child: Text(
                        'Developed by Abhijith Jeejamon',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                ]),
              ),
            ],
          ),
          const Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: SafeArea(top: false, child: MiniPlayer()),
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.value,
    required this.label,
    this.onTap,
  });

  final String value;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: PressScale(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            children: [
              Text(
                value,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
