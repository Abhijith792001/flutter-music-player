import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spotify_app/data/music_source.dart';
import 'package:spotify_app/providers/library_provider.dart';
import 'package:spotify_app/providers/music_source_provider.dart';

@immutable
class SearchState {
  const SearchState({
    this.query = '',
    this.filter = MusicSearchFilter.all,
    this.results = const SearchPageResult(),
    this.suggestions = const [],
    this.livePreview = const SearchPageResult(),
    this.showSuggestions = false,
    this.isInputActive = false,
    this.isLoading = false,
    this.isLoadingMore = false,
    this.errorMessage,
    this.hasSearched = false,
  });

  final String query;
  final MusicSearchFilter filter;
  final SearchPageResult results;
  final List<String> suggestions;
  final SearchPageResult livePreview;
  final bool showSuggestions;
  final bool isInputActive;
  final bool isLoading;
  final bool isLoadingMore;
  final String? errorMessage;
  final bool hasSearched;

  bool get hasMore => results.nextPageToken != null;

  SearchState copyWith({
    String? query,
    MusicSearchFilter? filter,
    SearchPageResult? results,
    List<String>? suggestions,
    SearchPageResult? livePreview,
    bool? showSuggestions,
    bool? isInputActive,
    bool? isLoading,
    bool? isLoadingMore,
    String? errorMessage,
    bool clearError = false,
    bool? hasSearched,
  }) {
    return SearchState(
      query: query ?? this.query,
      filter: filter ?? this.filter,
      results: results ?? this.results,
      suggestions: suggestions ?? this.suggestions,
      livePreview: livePreview ?? this.livePreview,
      showSuggestions: showSuggestions ?? this.showSuggestions,
      isInputActive: isInputActive ?? this.isInputActive,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      hasSearched: hasSearched ?? this.hasSearched,
    );
  }
}

class SearchNotifier extends StateNotifier<SearchState> {
  SearchNotifier(this._source, {void Function(String query)? onSearchCommitted})
      : _onSearchCommitted = onSearchCommitted,
        super(const SearchState());

  final MusicSource _source;
  final void Function(String query)? _onSearchCommitted;
  int _requestToken = 0;
  int _suggestionToken = 0;

  void enterSearchMode() {
    if (state.isInputActive) return;
    state = state.copyWith(isInputActive: true);
  }

  void exitSearchMode() {
    _requestToken++;
    _suggestionToken++;
    state = SearchState(filter: state.filter);
  }

  Future<void> fetchSuggestions(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      _suggestionToken++;
      state = state.copyWith(
        query: '',
        suggestions: const [],
        livePreview: const SearchPageResult(),
        showSuggestions: false,
      );
      return;
    }

    final token = ++_suggestionToken;
    state = state.copyWith(
      query: trimmed,
      isInputActive: true,
      showSuggestions: true,
    );

    unawaited(
      _source
          .getSuggestions(trimmed)
          .catchError((_) => const <String>[])
          .then((suggestions) {
        if (token == _suggestionToken) {
          state = state.copyWith(suggestions: suggestions);
        }
      }),
    );
    unawaited(
      _source
          .searchPaged(trimmed, filter: MusicSearchFilter.all)
          .catchError((_) => const SearchPageResult())
          .then((preview) {
        if (token == _suggestionToken) {
          state = state.copyWith(livePreview: preview);
        }
      }),
    );
  }

  Future<void> search(
    String query, {
    MusicSearchFilter? filter,
    bool recordHistory = true,
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      clear();
      return;
    }

    final activeFilter = filter ?? state.filter;
    final token = ++_requestToken;
    _suggestionToken++;

    state = state.copyWith(
      query: trimmed,
      filter: activeFilter,
      isInputActive: true,
      isLoading: true,
      isLoadingMore: false,
      showSuggestions: false,
      clearError: true,
      hasSearched: true,
    );

    if (recordHistory) {
      _onSearchCommitted?.call(trimmed);
    }

    try {
      final page = await _source.searchPaged(trimmed, filter: activeFilter);
      if (token != _requestToken) return;
      state = state.copyWith(
        results: page,
        isLoading: false,
        clearError: true,
      );
    } on MusicSourceException catch (e) {
      if (token != _requestToken) return;
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.message,
      );
    } catch (_) {
      if (token != _requestToken) return;
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Unable to search right now. Please try again.',
      );
    }
  }

  Future<void> setFilter(MusicSearchFilter filter) async {
    if (state.filter == filter) return;
    if (!state.hasSearched || state.query.isEmpty) {
      state = state.copyWith(filter: filter);
      return;
    }
    await search(state.query, filter: filter, recordHistory: false);
  }

  Future<void> loadMore() async {
    final nextToken = state.results.nextPageToken;
    if (nextToken == null || state.isLoading || state.isLoadingMore) return;

    final token = _requestToken;
    state = state.copyWith(isLoadingMore: true);

    try {
      final nextPage = await _source.searchPaged(
        state.query,
        filter: state.filter,
        pageToken: nextToken,
      );
      if (token != _requestToken) return;

      final combined = SearchPageResult(
        tracks: [...state.results.tracks, ...nextPage.tracks],
        artists: [...state.results.artists, ...nextPage.artists],
        playlists: [...state.results.playlists, ...nextPage.playlists],
        nextPageToken: nextPage.nextPageToken,
      );
      state = state.copyWith(
        results: combined,
        isLoadingMore: false,
      );
    } catch (_) {
      if (token != _requestToken) return;
      state = state.copyWith(isLoadingMore: false);
    }
  }

  Future<void> retry() => search(state.query, recordHistory: false);

  /// Clears current query & results while keeping the search input focused.
  void clear() {
    _requestToken++;
    _suggestionToken++;
    state = SearchState(
      filter: state.filter,
      isInputActive: state.isInputActive,
    );
  }
}

final searchProvider = StateNotifierProvider<SearchNotifier, SearchState>((ref) {
  return SearchNotifier(
    ref.watch(musicSourceProvider),
    onSearchCommitted: (query) {
      ref.read(searchHistoryProvider.notifier).addQuery(query);
    },
  );
});
