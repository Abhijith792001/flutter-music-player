import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spotify_app/data/music_source.dart';
import 'package:spotify_app/models/track.dart';
import 'package:spotify_app/providers/library_provider.dart';
import 'package:spotify_app/providers/player_provider.dart';
import 'package:spotify_app/providers/search_provider.dart';
import 'package:spotify_app/ui/screens/artist_screen.dart';
import 'package:spotify_app/ui/screens/playlist_screen.dart';
import 'package:spotify_app/ui/theme/colors.dart';
import 'package:spotify_app/ui/widgets/playlist_sheets.dart';
import 'package:spotify_app/ui/widgets/press_scale.dart';
import 'package:spotify_app/ui/widgets/shimmer_track_list.dart';
import 'package:spotify_app/ui/widgets/track_tile.dart';

/// Search screen with browse categories, search history, autocomplete,
/// filter chips, artist/album/playlist navigation, and PageToken pagination.
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  final ScrollController _scrollController = ScrollController();
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    _focusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 300) {
      ref.read(searchProvider.notifier).loadMore();
    }
  }

  void _onQueryChanged(String value) {
    setState(() {});
    _debounce?.cancel();
    if (value.trim().isEmpty) {
      ref.read(searchProvider.notifier).clear();
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 250), () {
      ref.read(searchProvider.notifier).fetchSuggestions(value);
    });
  }

  void _submitSearch(String value) {
    _debounce?.cancel();
    FocusScope.of(context).unfocus();
    final trimmed = value.trim();
    if (trimmed.isEmpty) return;
    _controller.text = trimmed;
    _controller.selection = TextSelection.collapsed(offset: trimmed.length);
    setState(() {});
    ref.read(searchProvider.notifier).search(trimmed);
  }

  void _clearQuery() {
    _debounce?.cancel();
    _controller.clear();
    setState(() {});
    ref.read(searchProvider.notifier).clear();
    _focusNode.requestFocus();
  }

  void _openSearchInput() {
    ref.read(searchProvider.notifier).enterSearchMode();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
  }

  void _exitSearchInput() {
    _debounce?.cancel();
    _focusNode.unfocus();
    _controller.clear();
    setState(() {});
    ref.read(searchProvider.notifier).exitSearchMode();
  }

  void _fillQueryFromSuggestion(String value) {
    _debounce?.cancel();
    _controller.text = value;
    _controller.selection = TextSelection.collapsed(offset: value.length);
    setState(() {});
    _focusNode.requestFocus();
    ref.read(searchProvider.notifier).fetchSuggestions(value);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<SearchState>(searchProvider, (prev, next) {
      if (next.query.isNotEmpty &&
          prev?.query != next.query &&
          _controller.text.trim() != next.query) {
        _controller.text = next.query;
        _controller.selection =
            TextSelection.collapsed(offset: next.query.length);
        setState(() {});
      } else if (prev != null &&
          prev.isInputActive &&
          !next.isInputActive &&
          next.query.isEmpty) {
        _debounce?.cancel();
        _focusNode.unfocus();
        _controller.clear();
        setState(() {});
      }
    });

    final searchState = ref.watch(searchProvider);
    final playerState = ref.watch(playerProvider);
    final history = ref.watch(searchHistoryProvider);
    final textTheme = Theme.of(context).textTheme;
    final inActiveSearch =
        searchState.isInputActive || searchState.hasSearched;

    return SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!inActiveSearch) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
              child: Text('Search', style: textTheme.headlineMedium),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: _openSearchInput,
                child: Container(
                  height: 46,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: AppColors.textPrimary,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.search_rounded,
                        color: AppColors.black,
                        size: 24,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'What do you want to listen to?',
                        style: textTheme.bodyLarge?.copyWith(
                          color: AppColors.black.withValues(alpha: 0.7),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ] else
            Container(
              color: AppColors.surface,
              padding: const EdgeInsets.fromLTRB(4, 8, 8, 8),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Back',
                    onPressed: _exitSearchInput,
                    icon: const Icon(
                      Icons.arrow_back_rounded,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  Expanded(
                    child: Container(
                      height: 40,
                      decoration: BoxDecoration(
                        color: AppColors.elevated,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: TextField(
                        controller: _controller,
                        focusNode: _focusNode,
                        onChanged: _onQueryChanged,
                        onSubmitted: _submitSearch,
                        textInputAction: TextInputAction.search,
                        style: textTheme.bodyLarge?.copyWith(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w500,
                        ),
                        cursorColor: AppColors.accentGreen,
                        decoration: InputDecoration(
                          hintText: 'What do you want to listen to?',
                          hintStyle: textTheme.bodyMedium?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          suffixIcon: _controller.text.isNotEmpty
                              ? IconButton(
                                  onPressed: _clearQuery,
                                  icon: const Icon(
                                    Icons.close_rounded,
                                    color: AppColors.textSecondary,
                                    size: 20,
                                  ),
                                )
                              : null,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (searchState.hasSearched && !searchState.showSuggestions)
            _FilterChipsRow(
              selected: searchState.filter,
              onSelected: (f) => ref.read(searchProvider.notifier).setFilter(f),
            ),
          const SizedBox(height: 8),
          Expanded(
            child: _buildBody(searchState, playerState, history),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(
    SearchState searchState,
    AppPlayerState playerState,
    List<String> history,
  ) {
    if (searchState.showSuggestions && _controller.text.trim().isNotEmpty) {
      return _SuggestionsList(
        query: _controller.text.trim(),
        suggestions: searchState.suggestions,
        livePreview: searchState.livePreview,
        activeTrackId: playerState.currentTrack?.id,
        isPlayerLoading: playerState.isLoading,
        onTapSuggestion: _submitSearch,
        onFillSuggestion: _fillQueryFromSuggestion,
        onTapTrack: (tracks, index) {
          FocusScope.of(context).unfocus();
          ref.read(playerProvider.notifier).playFromList(
                tracks,
                index,
                sourceLabel: 'Search',
              );
        },
        onPreResolveTrack: (track) =>
            ref.read(playerProvider.notifier).preResolveTrack(track),
        onMoreTrack: (track) => showTrackOptionsSheet(context, ref, track),
      );
    }

    if (searchState.isLoading) {
      return const ShimmerTrackList();
    }

    if (searchState.errorMessage != null) {
      return _ErrorView(
        message: searchState.errorMessage!,
        onRetry: () => ref.read(searchProvider.notifier).retry(),
      );
    }

    if (!searchState.hasSearched) {
      if (searchState.isInputActive) {
        return _ActiveEmptySearchView(
          history: history,
          onTapQuery: _submitSearch,
          onRemoveHistory: (q) =>
              ref.read(searchHistoryProvider.notifier).removeQuery(q),
          onClearHistory: () =>
              ref.read(searchHistoryProvider.notifier).clear(),
        );
      }
      return _IdleSearchView(
        history: history,
        onTapQuery: _submitSearch,
        onRemoveHistory: (q) =>
            ref.read(searchHistoryProvider.notifier).removeQuery(q),
        onClearHistory: () => ref.read(searchHistoryProvider.notifier).clear(),
      );
    }

    final results = searchState.results;
    if (results.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.search_off_rounded,
                size: 48,
                color: AppColors.iconSubdued,
              ),
              const SizedBox(height: 12),
              Text(
                'Couldn\'t find "${searchState.query}"',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 6),
              Text(
                'Try searching again using a different spelling or filter.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      );
    }

    return CustomScrollView(
      controller: _scrollController,
      slivers: [
        if (results.artists.isNotEmpty) ...[
          if (searchState.filter == MusicSearchFilter.all)
            const _SectionLabel('Artists'),
          SliverList.builder(
            itemCount: results.artists.length,
            itemBuilder: (context, index) =>
                _ArtistRow(artist: results.artists[index]),
          ),
        ],
        if (results.playlists.isNotEmpty) ...[
          if (searchState.filter == MusicSearchFilter.all)
            _SectionLabel(
              results.playlists.first.isAlbum ? 'Albums' : 'Playlists',
            ),
          SliverList.builder(
            itemCount: results.playlists.length,
            itemBuilder: (context, index) =>
                _CatalogPlaylistRow(playlist: results.playlists[index]),
          ),
        ],
        if (results.tracks.isNotEmpty) ...[
          if (searchState.filter == MusicSearchFilter.all &&
              (results.artists.isNotEmpty || results.playlists.isNotEmpty))
            const _SectionLabel('Songs'),
          SliverList.builder(
            itemCount: results.tracks.length,
            itemBuilder: (context, index) {
              final track = results.tracks[index];
              final isActive = playerState.currentTrack == track;
              return TrackTile(
                track: track,
                isActive: isActive,
                isLoading: isActive && playerState.isLoading,
                onTapDown: () =>
                    ref.read(playerProvider.notifier).preResolveTrack(track),
                onTap: () {
                  FocusScope.of(context).unfocus();
                  ref.read(playerProvider.notifier).playFromList(
                        results.tracks,
                        index,
                        sourceLabel: 'Search',
                      );
                },
                onMore: () => showTrackOptionsSheet(context, ref, track),
              );
            },
          ),
        ],
        if (searchState.isLoadingMore)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: AppColors.accentGreen,
                  ),
                ),
              ),
            ),
          ),
        const SliverToBoxAdapter(child: SizedBox(height: 92)),
      ],
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.title);
  final String title;

  @override
  Widget build(BuildContext context) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
        child: Text(
          title,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
        ),
      ),
    );
  }
}

class _FilterChipsRow extends StatelessWidget {
  const _FilterChipsRow({
    required this.selected,
    required this.onSelected,
  });

  final MusicSearchFilter selected;
  final ValueChanged<MusicSearchFilter> onSelected;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 46,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
        itemCount: MusicSearchFilter.values.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final filter = MusicSearchFilter.values[index];
          final active = filter == selected;
          return GestureDetector(
            onTap: () => onSelected(filter),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(
                color: active ? AppColors.accentGreen : AppColors.elevated,
                borderRadius: BorderRadius.circular(20),
              ),
              alignment: Alignment.center,
              child: Text(
                filter.label,
                style: TextStyle(
                  color: active ? AppColors.black : AppColors.textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _SuggestionsList extends StatelessWidget {
  const _SuggestionsList({
    required this.query,
    required this.suggestions,
    required this.livePreview,
    required this.activeTrackId,
    required this.isPlayerLoading,
    required this.onTapSuggestion,
    required this.onFillSuggestion,
    required this.onTapTrack,
    required this.onPreResolveTrack,
    required this.onMoreTrack,
  });

  final String query;
  final List<String> suggestions;
  final SearchPageResult livePreview;
  final String? activeTrackId;
  final bool isPlayerLoading;
  final ValueChanged<String> onTapSuggestion;
  final ValueChanged<String> onFillSuggestion;
  final void Function(List<Track> tracks, int index) onTapTrack;
  final ValueChanged<Track> onPreResolveTrack;
  final ValueChanged<Track> onMoreTrack;

  @override
  Widget build(BuildContext context) {
    final textItems =
        (suggestions.isNotEmpty ? suggestions : [query]).take(5).toList();
    final previewArtists = livePreview.artists.take(2).toList();
    final previewTracks = livePreview.tracks.take(6).toList();

    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.only(bottom: 92),
      children: [
        for (final text in textItems)
          ListTile(
            dense: true,
            leading: const Icon(
              Icons.search_rounded,
              color: AppColors.iconSubdued,
              size: 22,
            ),
            title: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: IconButton(
              tooltip: 'Fill search',
              onPressed: () => onFillSuggestion(text),
              icon: const Icon(
                Icons.north_west_rounded,
                color: AppColors.iconSubdued,
                size: 18,
              ),
            ),
            onTap: () => onTapSuggestion(text),
          ),
        for (final artist in previewArtists) _ArtistRow(artist: artist),
        for (var i = 0; i < previewTracks.length; i++)
          TrackTile(
            track: previewTracks[i],
            isActive: activeTrackId == previewTracks[i].id,
            isLoading: activeTrackId == previewTracks[i].id && isPlayerLoading,
            onTapDown: () => onPreResolveTrack(previewTracks[i]),
            onTap: () => onTapTrack(previewTracks, i),
            onMore: () => onMoreTrack(previewTracks[i]),
          ),
      ],
    );
  }
}

class _ActiveEmptySearchView extends StatelessWidget {
  const _ActiveEmptySearchView({
    required this.history,
    required this.onTapQuery,
    required this.onRemoveHistory,
    required this.onClearHistory,
  });

  final List<String> history;
  final ValueChanged<String> onTapQuery;
  final ValueChanged<String> onRemoveHistory;
  final VoidCallback onClearHistory;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    if (history.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Play what you love',
                textAlign: TextAlign.center,
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Search for artists, songs, albums, and playlists.',
                textAlign: TextAlign.center,
                style: textTheme.bodySmall,
              ),
            ],
          ),
        ),
      );
    }

    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 92),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Recent searches',
              style:
                  textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            TextButton(
              onPressed: onClearHistory,
              child: const Text(
                'Clear',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
              ),
            ),
          ],
        ),
        for (final item in history.take(8))
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(
              Icons.history_rounded,
              color: AppColors.iconSubdued,
            ),
            title: Text(
              item,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: IconButton(
              onPressed: () => onRemoveHistory(item),
              icon: const Icon(
                Icons.close_rounded,
                size: 18,
                color: AppColors.iconSubdued,
              ),
            ),
            onTap: () => onTapQuery(item),
          ),
      ],
    );
  }
}

class _ArtistRow extends StatelessWidget {
  const _ArtistRow({required this.artist});

  final CatalogArtist artist;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return PressScale(
      scaleFactor: 0.985,
      child: InkWell(
        onTap: () {
          FocusScope.of(context).unfocus();
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => ArtistScreen(artist: artist),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              ClipOval(
                child: SizedBox(
                  width: 50,
                  height: 50,
                  child: artist.thumbnailUrl.isNotEmpty
                      ? CachedNetworkImage(
                          imageUrl: artist.thumbnailUrl,
                          fit: BoxFit.cover,
                        )
                      : Container(
                          color: AppColors.elevated,
                          child: const Icon(
                            Icons.person_rounded,
                            color: AppColors.iconSubdued,
                          ),
                        ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            artist.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodyLarge,
                          ),
                        ),
                        if (artist.isVerified) ...[
                          const SizedBox(width: 4),
                          const Icon(
                            Icons.verified_rounded,
                            size: 16,
                            color: AppColors.accentGreen,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text('Artist', style: textTheme.bodySmall),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.iconSubdued,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CatalogPlaylistRow extends StatelessWidget {
  const _CatalogPlaylistRow({required this.playlist});

  final CatalogPlaylist playlist;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final kind = playlist.isAlbum ? 'Album' : 'Playlist';
    return PressScale(
      scaleFactor: 0.985,
      child: InkWell(
        onTap: () {
          FocusScope.of(context).unfocus();
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => PlaylistScreen.remote(playlist: playlist),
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
                  width: 50,
                  height: 50,
                  child: playlist.thumbnailUrl.isNotEmpty
                      ? CachedNetworkImage(
                          imageUrl: playlist.thumbnailUrl,
                          fit: BoxFit.cover,
                        )
                      : Container(
                          color: AppColors.elevated,
                          child: const Icon(
                            Icons.album_rounded,
                            color: AppColors.iconSubdued,
                          ),
                        ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      playlist.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodyLarge,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$kind • ${playlist.artistOrAuthor}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.iconSubdued,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _IdleSearchView extends StatelessWidget {
  const _IdleSearchView({
    required this.history,
    required this.onTapQuery,
    required this.onRemoveHistory,
    required this.onClearHistory,
  });

  final List<String> history;
  final ValueChanged<String> onTapQuery;
  final ValueChanged<String> onRemoveHistory;
  final VoidCallback onClearHistory;

  static const _labels = [
    'Pop Hits',
    'Chill Lo-Fi',
    'Hip-Hop',
    'Indie Mix',
    'Electronic',
    'Acoustic',
  ];

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 92),
      children: [
        if (history.isNotEmpty) ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Recent searches',
                style:
                    textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              TextButton(
                onPressed: onClearHistory,
                child: const Text(
                  'Clear',
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                ),
              ),
            ],
          ),
          for (final item in history.take(6))
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(
                Icons.history_rounded,
                color: AppColors.iconSubdued,
              ),
              title: Text(
                item,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: IconButton(
                onPressed: () => onRemoveHistory(item),
                icon: const Icon(
                  Icons.close_rounded,
                  size: 18,
                  color: AppColors.iconSubdued,
                ),
              ),
              onTap: () => onTapQuery(item),
            ),
          const SizedBox(height: 12),
        ],
        Text(
          'Browse all',
          style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 12),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.85,
          ),
          itemCount: _labels.length,
          itemBuilder: (context, index) {
            final label = _labels[index];
            final color = AppColors.browseTilePalette[
                index % AppColors.browseTilePalette.length];
            return PressScale(
              onTap: () => onTapQuery(label),
              child: Container(
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(8),
                ),
                padding: const EdgeInsets.all(14),
                alignment: Alignment.topLeft,
                child: Text(
                  label,
                  style: textTheme.titleMedium?.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.wifi_off_rounded,
              size: 44,
              color: AppColors.iconSubdued,
            ),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: AppColors.textSecondary,
                  ),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: onRetry,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.textPrimary,
                foregroundColor: AppColors.black,
                shape: const StadiumBorder(),
                padding:
                    const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
              ),
              child: const Text(
                'Retry',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
