/// Which PARIYOJANA data silo a search result comes from.
enum SearchSilo {
  idea,
  project,
  researchPaper,
  jobApplication,
}

extension SearchSiloX on SearchSilo {
  String get label {
    switch (this) {
      case SearchSilo.idea:
        return 'Idea Vault';
      case SearchSilo.project:
        return 'Projects';
      case SearchSilo.researchPaper:
        return 'Research';
      case SearchSilo.jobApplication:
        return 'Jobs';
    }
  }

  String get emoji {
    switch (this) {
      case SearchSilo.idea:
        return'IDEA';
      case SearchSilo.project:
        return'•';
      case SearchSilo.researchPaper:
        return'DOC';
      case SearchSilo.jobApplication:
        return'JOB';
    }
  }

  String get route {
    switch (this) {
      case SearchSilo.idea:
        return '/ideas';
      case SearchSilo.project:
        return '/projects';
      case SearchSilo.researchPaper:
        return '/research';
      case SearchSilo.jobApplication:
        return '/jobs';
    }
  }
}

/// A single result from the Universal Intelligence Search.
///
/// [silo]    — which data table the result came from
/// [rowId]   — primary key in the source table (for detail navigation)
/// [title]   — primary display text (name/content/company headline)
/// [snippet] — FTS5 snippet with *term* markers around matched tokens
/// [rank]    — BM25 relevance score from SQLite (negative; closer to 0 = better)
class SearchResult {
  final SearchSilo silo;
  final int rowId;
  final String title;
  final String snippet;
  final double rank;

  const SearchResult({
    required this.silo,
    required this.rowId,
    required this.title,
    required this.snippet,
    required this.rank,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SearchResult &&
          runtimeType == other.runtimeType &&
          silo == other.silo &&
          rowId == other.rowId;

  @override
  int get hashCode => Object.hash(silo, rowId);

  /// Deep-link path for this result (e.g. "/projects/42")
  String get detailPath => '${silo.route}/$rowId';
}
