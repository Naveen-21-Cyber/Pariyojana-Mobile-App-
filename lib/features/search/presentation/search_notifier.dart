import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/database/database.dart';
import '../data/search_repository.dart';
import '../domain/search_result.dart';

/// State emitted by [SearchNotifier].
class SearchState {
  final String query;
  final List<SearchResult> results;
  final bool isLoading;
  final String? error;

  const SearchState({
    this.query = '',
    this.results = const [],
    this.isLoading = false,
    this.error,
  });

  SearchState copyWith({
    String? query,
    List<SearchResult>? results,
    bool? isLoading,
    String? error,
  }) {
    return SearchState(
      query: query ?? this.query,
      results: results ?? this.results,
      isLoading: isLoading ?? this.isLoading,
      error: error,
    );
  }

  /// Results grouped by silo, preserving BM25 order within each group.
  Map<SearchSilo, List<SearchResult>> get grouped {
    final map = <SearchSilo, List<SearchResult>>{};
    for (final r in results) {
      map.putIfAbsent(r.silo, () => []).add(r);
    }
    return map;
  }

  bool get isEmpty => results.isEmpty && !isLoading && query.isNotEmpty;
  bool get hasResults => results.isNotEmpty;
}

/// Riverpod notifier driving the search screen.
///
/// Debounces input by 300 ms and fires FTS5 queries only when
/// [query] is at least 2 characters long.
class SearchNotifier extends StateNotifier<SearchState> {
  final SearchRepository _repo;
  final VelvetDatabase? _db;

  Timer? _debounce;

  SearchNotifier(this._repo, this._db) : super(const SearchState());

  /// Called on every keystroke from the search field.
  void onQueryChanged(String query) {
    _debounce?.cancel();

    if (query.trim().length < 2) {
      state = SearchState(query: query, results: const [], isLoading: false);
      return;
    }

    state = state.copyWith(query: query, isLoading: true, error: null);

    _debounce = Timer(const Duration(milliseconds: 300), () async {
      final db = _db;
      if (db == null) {
        state = state.copyWith(isLoading: false, error: 'Vault is locked.');
        return;
      }
      try {
        final results = await _repo.search(query, db);
        if (mounted) {
          state = state.copyWith(
            query: query,
            results: results,
            isLoading: false,
          );
        }
      } catch (e) {
        if (mounted) {
          state = state.copyWith(isLoading: false, error: 'Search failed.');
        }
      }
    });
  }

  /// Clear results and reset to initial state.
  void clear() {
    _debounce?.cancel();
    state = const SearchState();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }
}

final searchRepositoryProvider = Provider<SearchRepository>((ref) {
  return SearchRepository();
});

final searchProvider = StateNotifierProvider.autoDispose<SearchNotifier, SearchState>((ref) {
  final repo = ref.watch(searchRepositoryProvider);
  final db = ref.watch(databaseProvider);
  return SearchNotifier(repo, db);
});
