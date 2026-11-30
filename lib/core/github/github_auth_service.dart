import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:logger/logger.dart';
import '../security/auth_service.dart';
import '../security/secure_storage_service.dart';
import '../security/security_sanitizer.dart';

// ─── Storage keys ────────────────────────────────────────────────────────────

const _kTokenKey = 'velvet_github_token';
const _kPatKey = 'velvet_github_pat';
const _kLoginKey = 'velvet_github_login';
const _kNameKey = 'velvet_github_name';
const _kAvatarKey = 'velvet_github_avatar_url';
const _kPublicReposKey = 'velvet_github_public_repos';
const _kPrivateReposKey = 'velvet_github_private_repos';
const _kAuthModeKey = 'velvet_github_auth_mode';

// ─── State ───────────────────────────────────────────────────────────────────

enum GitHubAuthStatus { idle, loading, connected, error }

class GitHubAuthState {
  final GitHubAuthStatus status;
  final String? login;
  final String? name;
  final String? avatarUrl;
  final int publicRepos;
  final int? privateRepos;
  final String? errorMessage;
  final bool isPublicProfileOnly;

  bool get isConnected => status == GitHubAuthStatus.connected;
  bool get isLoading => status == GitHubAuthStatus.loading;

  const GitHubAuthState({
    this.status = GitHubAuthStatus.idle,
    this.login,
    this.name,
    this.avatarUrl,
    this.publicRepos = 0,
    this.privateRepos,
    this.errorMessage,
    this.isPublicProfileOnly = false,
  });

  GitHubAuthState copyWith({
    GitHubAuthStatus? status,
    String? login,
    String? name,
    String? avatarUrl,
    int? publicRepos,
    int? privateRepos,
    String? errorMessage,
    bool? isPublicProfileOnly,
  }) =>
      GitHubAuthState(
        status: status ?? this.status,
        login: login ?? this.login,
        name: name ?? this.name,
        avatarUrl: avatarUrl ?? this.avatarUrl,
        publicRepos: publicRepos ?? this.publicRepos,
        privateRepos: privateRepos ?? this.privateRepos,
        errorMessage: errorMessage ?? this.errorMessage,
        isPublicProfileOnly: isPublicProfileOnly ?? this.isPublicProfileOnly,
      );
}

// ─── Service ─────────────────────────────────────────────────────────────────

/// Manages GitHub Authentication via OAuth WebView code exchange and PAT.
///
/// Security: client_id and client_secret are read exclusively from .env.
/// They are never hardcoded in source. If missing from .env, sign-in is
/// disabled and a clear error message is shown.
class GitHubAuthService extends StateNotifier<GitHubAuthState> {
  final SecureStorageService _storage;
  final _log = Logger();
  String? _pendingOAuthState;

  static const String _kRedirectUri = 'pariyojana://oauth/callback';

  GitHubAuthService(this._storage) : super(const GitHubAuthState()) {
    _loadPersistedSession();
  }

  /// Generates and arms a cryptographically secure OAuth state parameter (anti-CSRF).
  String createOAuthState() {
    final rng = Random.secure();
    const chars = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final state = List.generate(32, (_) => chars[rng.nextInt(chars.length)]).join();
    _pendingOAuthState = state;
    return state;
  }

  /// Validates the OAuth state returned from the redirect against the pending session.
  /// Uses constant-time comparison and enforces single-use consumption.
  bool validateOAuthState(String? incomingState) {
    if (_pendingOAuthState == null || incomingState == null) return false;
    final isValid = SecuritySanitizer.constantTimeEquals(_pendingOAuthState!, incomingState);
    _pendingOAuthState = null;
    return isValid;
  }

  // ── Credential accessors (env-only, no hardcoded fallback) ─────────────────

  /// Returns the OAuth App client ID from --dart-define or .env, or null if not configured.
  String? get clientId {
    try {
      const fromDefine = String.fromEnvironment('GITHUB_CLIENT_ID');
      if (fromDefine.isNotEmpty) return fromDefine;
      if (dotenv.isInitialized) {
        final v = dotenv.env['GITHUB_CLIENT_ID']?.trim();
        if (v != null && v.isNotEmpty) return v;
      }
    } catch (_) {}
    return null;
  }

  String? get _clientSecret {
    try {
      const fromDefine = String.fromEnvironment('GITHUB_CLIENT_SECRET');
      if (fromDefine.isNotEmpty) return fromDefine;
      if (dotenv.isInitialized) {
        final v = dotenv.env['GITHUB_CLIENT_SECRET']?.trim();
        if (v != null && v.isNotEmpty) return v;
      }
    } catch (_) {}
    return null;
  }

  String get redirectUri => _kRedirectUri;

  // ── Session persistence ───────────────────────────────────────────────────

  Future<void> _loadPersistedSession() async {
    try {
      var token = await _storage.readSetting(_kTokenKey);
      if (token == null || token.isEmpty) {
        token = await _storage.readSetting(_kPatKey);
      }
      final login = await _storage.readSetting(_kLoginKey) ?? '';
      final mode = await _storage.readSetting(_kAuthModeKey) ?? '';

      if ((token == null || token.isEmpty) && login.isEmpty) return;

      if (token != null && token.isNotEmpty && login.isEmpty) {
        await _fetchAndCacheProfile(token);
        return;
      }

      final name = await _storage.readSetting(_kNameKey);
      final avatar = await _storage.readSetting(_kAvatarKey);
      final pubStr = await _storage.readSetting(_kPublicReposKey);
      final privStr = await _storage.readSetting(_kPrivateReposKey);

      state = GitHubAuthState(
        status: GitHubAuthStatus.connected,
        login: login,
        name: name,
        avatarUrl: avatar,
        publicRepos: int.tryParse(pubStr ?? '0') ?? 0,
        privateRepos: privStr != null ? int.tryParse(privStr) : null,
        isPublicProfileOnly: (token == null || token.isEmpty) && mode == 'public',
      );
    } catch (e) {
      _log.w('[GitHubAuth] Failed to restore session: $e');
    }
  }

  // ── OAuth Code Exchange (called after in-app WebView captures the code) ────

  /// Exchanges the OAuth authorization code returned by the GitHub redirect
  /// for a persistent access token, then fetches and caches the user profile.
  Future<bool> connectViaOAuthCode(String code) async {
    final id = clientId;
    final secret = _clientSecret;

    if (id == null || secret == null) {
      state = state.copyWith(
        status: GitHubAuthStatus.error,
        errorMessage:
            'GitHub OAuth is not configured. Add GITHUB_CLIENT_ID and '
            'GITHUB_CLIENT_SECRET to your .env file.',
      );
      return false;
    }

    state = state.copyWith(status: GitHubAuthStatus.loading, errorMessage: null);

    try {
      final resp = await http
          .post(
            Uri.parse('https://github.com/login/oauth/access_token'),
            headers: {
              'Accept': 'application/json',
              'Content-Type': 'application/x-www-form-urlencoded',
            },
            body: 'client_id=$id'
                '&client_secret=$secret'
                '&code=$code'
                '&redirect_uri=${Uri.encodeComponent(_kRedirectUri)}',
          )
          .timeout(const Duration(seconds: 20));

      if (resp.statusCode != 200) {
        state = state.copyWith(
          status: GitHubAuthStatus.error,
          errorMessage: 'Token exchange failed (HTTP ${resp.statusCode}).',
        );
        return false;
      }

      final data = json.decode(resp.body) as Map<String, dynamic>;
      final token = data['access_token'] as String?;

      if (token != null && token.isNotEmpty) {
        await _storage.writeSetting(_kTokenKey, token);
        await _storage.writeSetting(_kPatKey, token);
        return await _fetchAndCacheProfile(token);
      } else {
        final errDesc =
            data['error_description'] as String? ?? 'OAuth authorization failed.';
        state = state.copyWith(
          status: GitHubAuthStatus.error,
          errorMessage: errDesc,
        );
        return false;
      }
    } on TimeoutException {
      state = state.copyWith(
        status: GitHubAuthStatus.error,
        errorMessage: 'GitHub did not respond in time. Please try again.',
      );
      return false;
    } catch (e) {
      state = state.copyWith(
        status: GitHubAuthStatus.error,
        errorMessage: 'Network error: ${e.toString().split(':').first}',
      );
      return false;
    }
  }

  // ── PAT / Manual Token ───────────────────────────────────────────────────

  /// Connect directly via a Personal Access Token.
  Future<bool> connectWithPat(String rawToken) async {
    final token = rawToken.trim();
    if (token.isEmpty) return false;

    state = state.copyWith(status: GitHubAuthStatus.loading, errorMessage: null);
    try {
      await _storage.writeSetting(_kTokenKey, token);
      await _storage.writeSetting(_kPatKey, token);
      await _storage.writeSetting(_kAuthModeKey, 'token');
      return await _fetchAndCacheProfile(token);
    } catch (e) {
      state = state.copyWith(
        status: GitHubAuthStatus.error,
        errorMessage: 'Invalid token or network error.',
      );
      return false;
    }
  }

  /// Zero-token quick sync: connects via public GitHub username for public repo import.
  Future<bool> connectViaUsername(String rawInput) async {
    var clean = rawInput
        .trim()
        .replaceAll(RegExp(r'^https?://(www\.)?github\.com/', caseSensitive: false), '')
        .replaceAll('@', '');
    if (clean.contains('/')) clean = clean.split('/').first;
    clean = clean.trim();

    if (!RegExp(r'^[a-zA-Z0-9-]{1,39}$').hasMatch(clean)) {
      state = state.copyWith(
        status: GitHubAuthStatus.error,
        errorMessage: 'Enter a valid GitHub username (letters, numbers, hyphens).',
      );
      return false;
    }

    state = state.copyWith(status: GitHubAuthStatus.loading, errorMessage: null);
    try {
      final resp = await http.get(
        Uri.parse('https://api.github.com/users/${Uri.encodeComponent(clean)}'),
        headers: {
          'Accept': 'application/vnd.github+json',
          'User-Agent': 'Pariyojana-App',
        },
      ).timeout(const Duration(seconds: 15));

      if (resp.statusCode == 200) {
        final data = json.decode(resp.body) as Map<String, dynamic>;
        final login = data['login'] as String? ?? clean;
        final name = data['name'] as String?;
        final avatar = data['avatar_url'] as String?;
        final publicRepos = (data['public_repos'] as int?) ?? 0;

        await _storage.writeSetting(_kTokenKey, '');
        await _storage.writeSetting(_kPatKey, '');
        await _storage.writeSetting(_kAuthModeKey, 'public');
        await _storage.writeSetting(_kLoginKey, login);
        if (name != null) await _storage.writeSetting(_kNameKey, name);
        if (avatar != null) await _storage.writeSetting(_kAvatarKey, avatar);
        await _storage.writeSetting(_kPublicReposKey, publicRepos.toString());

        state = GitHubAuthState(
          status: GitHubAuthStatus.connected,
          login: login,
          name: name,
          avatarUrl: avatar,
          publicRepos: publicRepos,
          privateRepos: null,
          isPublicProfileOnly: true,
        );
        return true;
      }

      state = state.copyWith(
        status: GitHubAuthStatus.error,
        errorMessage: resp.statusCode == 404
            ? 'GitHub user "@$clean" not found.'
            : 'GitHub error (HTTP ${resp.statusCode}).',
      );
      return false;
    } on TimeoutException {
      state = state.copyWith(
        status: GitHubAuthStatus.error,
        errorMessage: 'GitHub API timed out. Check connection.',
      );
      return false;
    } catch (e) {
      state = state.copyWith(
        status: GitHubAuthStatus.error,
        errorMessage: 'Could not connect: ${e.toString().split(':').first}',
      );
      return false;
    }
  }

  // ── Profile fetch ─────────────────────────────────────────────────────────

  Future<bool> _fetchAndCacheProfile(String token) async {
    try {
      final resp = await http.get(
        Uri.parse('https://api.github.com/user'),
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/vnd.github+json',
          'User-Agent': 'Pariyojana-App',
        },
      ).timeout(const Duration(seconds: 15));

      if (resp.statusCode == 200) {
        final data = json.decode(resp.body) as Map<String, dynamic>;
        final login = data['login'] as String? ?? '';
        final name = data['name'] as String?;
        final avatar = data['avatar_url'] as String?;
        final publicRepos = (data['public_repos'] as int?) ?? 0;
        final privateRepos = data['total_private_repos'] as int?;

        await _storage.writeSetting(_kAuthModeKey, 'token');
        await _storage.writeSetting(_kLoginKey, login);
        if (name != null) await _storage.writeSetting(_kNameKey, name);
        if (avatar != null) await _storage.writeSetting(_kAvatarKey, avatar);
        await _storage.writeSetting(_kPublicReposKey, publicRepos.toString());
        if (privateRepos != null) {
          await _storage.writeSetting(_kPrivateReposKey, privateRepos.toString());
        }

        state = GitHubAuthState(
          status: GitHubAuthStatus.connected,
          login: login,
          name: name,
          avatarUrl: avatar,
          publicRepos: publicRepos,
          privateRepos: privateRepos,
          isPublicProfileOnly: false,
        );
        _log.i('[GitHubAuth] Connected as @$login');
        return true;
      } else if (resp.statusCode == 401) {
        state = state.copyWith(
          status: GitHubAuthStatus.error,
          errorMessage: 'Token rejected by GitHub. Please sign in again.',
        );
        return false;
      } else {
        state = state.copyWith(
          status: GitHubAuthStatus.error,
          errorMessage: 'Could not fetch GitHub profile (${resp.statusCode}).',
        );
        return false;
      }
    } on TimeoutException {
      state = state.copyWith(
        status: GitHubAuthStatus.error,
        errorMessage: 'GitHub API timed out. Check your connection.',
      );
      return false;
    } catch (e) {
      state = state.copyWith(
        status: GitHubAuthStatus.error,
        errorMessage: 'Profile fetch failed: ${e.toString().split(':').first}',
      );
      return false;
    }
  }

  // ── Disconnect ────────────────────────────────────────────────────────────

  Future<void> disconnect() async {
    for (final key in [
      _kTokenKey,
      _kPatKey,
      _kLoginKey,
      _kNameKey,
      _kAvatarKey,
      _kPublicReposKey,
      _kPrivateReposKey,
      _kAuthModeKey,
    ]) {
      await _storage.writeSetting(key, '');
    }
    state = const GitHubAuthState(status: GitHubAuthStatus.idle);
    _log.i('[GitHubAuth] Disconnected.');
  }

  /// Resets error state back to idle (e.g. user dismissed the error).
  void resetError() {
    if (state.status == GitHubAuthStatus.error) {
      state = const GitHubAuthState(status: GitHubAuthStatus.idle);
    }
  }
}

// ─── Provider ────────────────────────────────────────────────────────────────

final gitHubAuthServiceProvider =
    StateNotifierProvider<GitHubAuthService, GitHubAuthState>((ref) {
  final storage = ref.watch(secureStorageProvider);
  return GitHubAuthService(storage);
});
