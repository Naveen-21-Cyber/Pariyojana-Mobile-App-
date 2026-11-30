import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:logger/logger.dart';
import '../github/github_auth_service.dart';
import '../security/auth_service.dart';
import '../security/secure_storage_service.dart';

// ─── Model ───────────────────────────────────────────────────────────────────

class GitHubRepo {
  final int id;
  final String name;
  final String fullName;
  final String? description;
  final String? language;
  final String htmlUrl;
  final bool isPrivate;
  final bool isFork;
  final int stars;
  final int forks;
  final DateTime? updatedAt;
  final String? defaultBranch;

  const GitHubRepo({
    required this.id,
    required this.name,
    required this.fullName,
    this.description,
    this.language,
    required this.htmlUrl,
    required this.isPrivate,
    required this.isFork,
    required this.stars,
    required this.forks,
    this.updatedAt,
    this.defaultBranch,
  });

  factory GitHubRepo.fromJson(Map<String, dynamic> json) {
    return GitHubRepo(
      id: json['id'] as int,
      name: json['name'] as String,
      fullName: json['full_name'] as String,
      description: json['description'] as String?,
      language: json['language'] as String?,
      htmlUrl: json['html_url'] as String,
      isPrivate: json['private'] as bool? ?? false,
      isFork: json['fork'] as bool? ?? false,
      stars: json['stargazers_count'] as int? ?? 0,
      forks: json['forks_count'] as int? ?? 0,
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'] as String)
          : null,
      defaultBranch: json['default_branch'] as String?,
    );
  }

  /// Returns a display-friendly description with a fallback.
  String get displayDescription =>
      (description != null && description!.isNotEmpty)
          ? description!
          : 'No description provided';
}

// ─── State ───────────────────────────────────────────────────────────────────

enum GitHubRepoLoadStatus { idle, loading, loaded, error }

class GitHubRepoState {
  final GitHubRepoLoadStatus status;
  final List<GitHubRepo> repos;
  final String? errorMessage;

  const GitHubRepoState({
    this.status = GitHubRepoLoadStatus.idle,
    this.repos = const [],
    this.errorMessage,
  });

  bool get hasData => repos.isNotEmpty;
  bool get isLoading => status == GitHubRepoLoadStatus.loading;

  GitHubRepoState copyWith({
    GitHubRepoLoadStatus? status,
    List<GitHubRepo>? repos,
    String? errorMessage,
  }) =>
      GitHubRepoState(
        status: status ?? this.status,
        repos: repos ?? this.repos,
        errorMessage: errorMessage ?? this.errorMessage,
      );
}

// ─── Service ─────────────────────────────────────────────────────────────────

/// Fetches all repositories (owned + collaborated) for the authenticated
/// GitHub user. Sorted by last updated. Caches token lookup via SecureStorage.
class GitHubRepoService extends StateNotifier<GitHubRepoState> {
  final SecureStorageService _storage;
  final _log = Logger();

  static const _kTokenKey = 'velvet_github_token';
  static const _kPatKey = 'velvet_github_pat';
  static const _kLoginKey = 'velvet_github_login';

  GitHubRepoService(this._storage) : super(const GitHubRepoState());

  Future<String?> _getToken() async {
    var t = await _storage.readSetting(_kTokenKey);
    if (t != null && t.isNotEmpty) return t;
    t = await _storage.readSetting(_kPatKey);
    if (t != null && t.isNotEmpty) return t;
    return null;
  }

  /// Load all repos the user owns or collaborates on (authenticated), or public repos by login.
  Future<void> loadRepos({bool forceRefresh = false}) async {
    if (!forceRefresh && state.status == GitHubRepoLoadStatus.loaded) return;

    final token = await _getToken();
    final login = await _storage.readSetting(_kLoginKey) ?? '';
    if (token == null && login.isEmpty) {
      state = const GitHubRepoState(
        status: GitHubRepoLoadStatus.error,
        errorMessage: 'Not connected to GitHub.',
      );
      return;
    }

    state = state.copyWith(status: GitHubRepoLoadStatus.loading, errorMessage: null);

    try {
      final repos = <GitHubRepo>[];
      int page = 1;
      const perPage = 100;

      // Paginate: GitHub returns max 100 per page.
      while (true) {
        final uri = token != null
            ? Uri.parse(
                'https://api.github.com/user/repos'
                '?type=all'
                '&sort=updated'
                '&direction=desc'
                '&per_page=$perPage'
                '&page=$page',
              )
            : Uri.parse(
                'https://api.github.com/users/${Uri.encodeComponent(login)}/repos'
                '?sort=updated'
                '&direction=desc'
                '&per_page=$perPage'
                '&page=$page',
              );
        final headers = <String, String>{
          'Accept': 'application/vnd.github+json',
          'User-Agent': 'Pariyojana-App',
          if (token != null) 'Authorization': 'Bearer $token',
        };
        final resp = await http.get(uri, headers: headers).timeout(const Duration(seconds: 20));

        if (resp.statusCode == 401) {
          state = const GitHubRepoState(
            status: GitHubRepoLoadStatus.error,
            errorMessage: 'GitHub token expired. Please sign in again.',
          );
          return;
        }

        if (resp.statusCode != 200) {
          state = state.copyWith(
            status: GitHubRepoLoadStatus.error,
            errorMessage: 'Failed to load repos (HTTP ${resp.statusCode}).',
          );
          return;
        }

        final batch = (json.decode(resp.body) as List)
            .cast<Map<String, dynamic>>()
            .map(GitHubRepo.fromJson)
            .toList();

        repos.addAll(batch);

        if (batch.length < perPage) break; // last page
        page++;
        if (page > 10) break; // safety cap: max 1000 repos
      }

      state = GitHubRepoState(
        status: GitHubRepoLoadStatus.loaded,
        repos: repos,
      );
      _log.i('[GitHubRepos] Loaded ${repos.length} repos');
    } catch (e) {
      state = state.copyWith(
        status: GitHubRepoLoadStatus.error,
        errorMessage: 'Could not load repos: ${e.toString().split(':').first}',
      );
    }
  }

  void reset() {
    state = const GitHubRepoState();
  }
}

// ─── Provider ────────────────────────────────────────────────────────────────

final gitHubRepoServiceProvider =
    StateNotifierProvider<GitHubRepoService, GitHubRepoState>((ref) {
  final storage = ref.watch(secureStorageProvider);
  final service = GitHubRepoService(storage);

  // Auto-load repos whenever the user becomes connected.
  ref.listen<GitHubAuthState>(gitHubAuthServiceProvider, (prev, next) {
    if (next.isConnected && prev?.isConnected != true) {
      service.loadRepos();
    }
    if (!next.isConnected) {
      service.reset();
    }
  });

  return service;
});
