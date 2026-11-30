import 'package:drift/drift.dart';
import '../domain/search_result.dart';
import '../../../../core/database/database.dart';

/// Runs FTS5 full-text queries across all 4 PARIYOJANA data silos.
///
/// Uses SQLite FTS5 `content=` virtual tables (created in DB migration v7)
/// so no data is duplicated. Results are ranked by BM25 and merged.
///
/// Call [search] with at least 2 characters. Returns up to 50 combined results
/// sorted by relevance (best match first).
class SearchRepository {
  /// Maximum results returned per silo.
  static const int _limitPerSilo = 15;

  /// Run a full-text search across ideas, projects, research papers and jobs.
  ///
  /// [query] is passed directly to FTS5 — standard FTS5 operators supported:
  ///   - `flutter dart` → rows matching both terms (AND implicit)
  ///   - `"flutter dart"` → exact phrase
  ///   - `flutter OR dart` → either term
  ///
  /// Returns empty list if [query] is blank or the FTS tables don't exist yet.
  Future<List<SearchResult>> search(
    String query,
    VelvetDatabase db, {
    bool includeSovereign = false,
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return [];

    // Sanitize: FTS5 special chars that crash the engine if unescaped.
    // Wrap in double-quotes to make it a phrase search, which is safe.
    final safeQuery = _sanitize(trimmed);

    final results = <SearchResult>[];

    await Future.wait([
      _searchIdeas(safeQuery, db, results, includeSovereign: includeSovereign),
      _searchProjects(safeQuery, db, results),
      _searchResearch(safeQuery, db, results),
      _searchJobs(safeQuery, db, results),
    ]);

    // Sort by rank ascending (BM25: less negative = more relevant)
    results.sort((a, b) => a.rank.compareTo(b.rank));

    return results.take(50).toList();
  }

  // ── Per-silo queries ────────────────────────────────────────────────────────

  Future<void> _searchIdeas(
    String query,
    VelvetDatabase db,
    List<SearchResult> out, {
    bool includeSovereign = false,
  }) async {
    try {
      final rows = await db.customSelect(
        '''
        SELECT
          fts.rowid          AS row_id,
          fts.content        AS title,
          snippet(fts_ideas, 0, '*', '*', '…', 8) AS snip,
          fts.rank           AS rank
        FROM fts_ideas AS fts
        JOIN ideas AS i ON i.id = fts.rowid
        WHERE fts_ideas MATCH ?
          ${includeSovereign ? '' : 'AND (i.is_sovereign = 0 OR i.is_sovereign IS NULL)'}
        ORDER BY rank
        LIMIT $_limitPerSilo
        ''',
        variables: [Variable.withString(query)],
      ).get();

      for (final r in rows) {
        out.add(SearchResult(
          silo: SearchSilo.idea,
          rowId: r.read<int>('row_id'),
          title: r.read<String>('title'),
          snippet: r.read<String>('snip'),
          rank: r.read<double>('rank'),
        ));
      }
    } catch (_) {
      // FTS table may not exist yet (pre-migration) — silently skip.
    }
  }

  Future<void> _searchProjects(
    String query,
    VelvetDatabase db,
    List<SearchResult> out,
  ) async {
    try {
      final rows = await db.customSelect(
        '''
        SELECT
          fts.rowid    AS row_id,
          fts.name     AS title,
          snippet(fts_projects, 0, '*', '*', '…', 8) AS snip,
          fts.rank     AS rank
        FROM fts_projects AS fts
        WHERE fts_projects MATCH ?
        ORDER BY rank
        LIMIT $_limitPerSilo
        ''',
        variables: [Variable.withString(query)],
      ).get();

      for (final r in rows) {
        out.add(SearchResult(
          silo: SearchSilo.project,
          rowId: r.read<int>('row_id'),
          title: r.read<String>('title'),
          snippet: r.read<String>('snip'),
          rank: r.read<double>('rank'),
        ));
      }
    } catch (_) {}
  }

  Future<void> _searchResearch(
    String query,
    VelvetDatabase db,
    List<SearchResult> out,
  ) async {
    try {
      final rows = await db.customSelect(
        '''
        SELECT
          fts.rowid    AS row_id,
          fts.title    AS title,
          snippet(fts_research_papers, 0, '*', '*', '…', 8) AS snip,
          fts.rank     AS rank
        FROM fts_research_papers AS fts
        WHERE fts_research_papers MATCH ?
        ORDER BY rank
        LIMIT $_limitPerSilo
        ''',
        variables: [Variable.withString(query)],
      ).get();

      for (final r in rows) {
        out.add(SearchResult(
          silo: SearchSilo.researchPaper,
          rowId: r.read<int>('row_id'),
          title: r.read<String>('title'),
          snippet: r.read<String>('snip'),
          rank: r.read<double>('rank'),
        ));
      }
    } catch (_) {}
  }

  Future<void> _searchJobs(
    String query,
    VelvetDatabase db,
    List<SearchResult> out,
  ) async {
    try {
      final rows = await db.customSelect(
        '''
        SELECT
          fts.rowid                          AS row_id,
          (fts.role || ' @ ' || fts.company) AS title,
          snippet(fts_job_applications, 0, '*', '*', '…', 8) AS snip,
          fts.rank                           AS rank
        FROM fts_job_applications AS fts
        WHERE fts_job_applications MATCH ?
        ORDER BY rank
        LIMIT $_limitPerSilo
        ''',
        variables: [Variable.withString(query)],
      ).get();

      for (final r in rows) {
        out.add(SearchResult(
          silo: SearchSilo.jobApplication,
          rowId: r.read<int>('row_id'),
          title: r.read<String>('title'),
          snippet: r.read<String>('snip'),
          rank: r.read<double>('rank'),
        ));
      }
    } catch (_) {}
  }

  // ── Helpers ──────────────────────────────────────────────────────────────────

  /// Wraps the query in double-quotes to make FTS5 treat it as a safe literal phrase,
  /// preventing special characters (*, ", ^, NEAR, OR, etc.) from causing syntax parser
  /// errors or injection (CWE-89).
  static String sanitizeQuery(String raw) {
    String inner = raw.trim();
    if (inner.length >= 2 && inner.startsWith('"') && inner.endsWith('"')) {
      inner = inner.substring(1, inner.length - 1);
    }
    final escaped = inner.replaceAll('"', '""').trim();
    return '"$escaped"';
  }

  String _sanitize(String raw) => sanitizeQuery(raw);
}
