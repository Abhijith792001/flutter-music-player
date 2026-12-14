import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spotify_app/providers/player_provider.dart';
import 'package:spotify_app/providers/search_provider.dart';
import 'package:spotify_app/ui/screens/home_screen.dart';
import 'package:spotify_app/ui/screens/library_screen.dart';
import 'package:spotify_app/ui/screens/search_screen.dart';
import 'package:spotify_app/ui/theme/colors.dart';
import 'package:spotify_app/ui/widgets/mini_player.dart';

/// Root scaffold hosting the Home, Search, and Your Library tabs,
/// the persistent [MiniPlayer], and the Spotify-style bottom navigation bar.
class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key});

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> {
  int _selectedIndex = 0;

  void _selectTab(int index) {
    if (_selectedIndex == index) return;
    setState(() => _selectedIndex = index);
  }

  void _openSearchWithQuery(String query) {
    _selectTab(1);
    ref.read(searchProvider.notifier).search(query);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<String?>(
      playerProvider.select((s) => s.errorMessage),
      (_, error) {
        if (error != null && mounted) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                content: Text(error),
                backgroundColor: AppColors.elevated,
                behavior: SnackBarBehavior.floating,
              ),
            );
          ref.read(playerProvider.notifier).clearError();
        }
      },
    );

    final searchState = ref.watch(searchProvider);
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final hasSearchStepBack = _selectedIndex == 1 &&
        (searchState.isInputActive ||
            searchState.hasSearched ||
            searchState.showSuggestions ||
            searchState.query.isNotEmpty);
    final canPopApp =
        _selectedIndex == 0 && !keyboardOpen && !hasSearchStepBack;

    return PopScope(
      canPop: canPopApp,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (keyboardOpen) {
          FocusManager.instance.primaryFocus?.unfocus();
          return;
        }
        if (hasSearchStepBack) {
          ref.read(searchProvider.notifier).exitSearchMode();
          return;
        }
        if (_selectedIndex != 0) {
          _selectTab(0);
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: Stack(
          children: [
            IndexedStack(
              index: _selectedIndex,
              children: [
                HomeScreen(onSearchQuery: _openSearchWithQuery),
                const SearchScreen(),
                const LibraryScreen(),
              ],
            ),
            const Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: MiniPlayer(),
            ),
          ],
        ),
        bottomNavigationBar: _SpotifyBottomNavBar(
          selectedIndex: _selectedIndex,
          onTap: _selectTab,
        ),
      ),
    );
  }
}

class _SpotifyBottomNavBar extends StatelessWidget {
  const _SpotifyBottomNavBar({
    required this.selectedIndex,
    required this.onTap,
  });

  final int selectedIndex;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            AppColors.background.withValues(alpha: 0.92),
            AppColors.background,
          ],
        ),
      ),
      child: SafeArea(
        top: false,
        maintainBottomViewPadding: true,
        child: SizedBox(
          height: 60,
          child: Row(
            children: [
              _NavItem(
                label: 'Home',
                icon: Icons.home_outlined,
                activeIcon: Icons.home_filled,
                selected: selectedIndex == 0,
                onTap: () => onTap(0),
              ),
              _NavItem(
                label: 'Search',
                icon: Icons.search_rounded,
                activeIcon: Icons.search_rounded,
                selected: selectedIndex == 1,
                onTap: () => onTap(1),
              ),
              _NavItem(
                label: 'Your Library',
                icon: Icons.library_music_outlined,
                activeIcon: Icons.library_music_rounded,
                selected: selectedIndex == 2,
                onTap: () => onTap(2),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.label,
    required this.icon,
    required this.activeIcon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final IconData activeIcon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.textPrimary : AppColors.textSecondary;
    return Expanded(
      child: InkWell(
        onTap: onTap,
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              selected ? activeIcon : icon,
              color: color,
              size: 26,
            ),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
