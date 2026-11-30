import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/github/github_auth_service.dart';
import '../../../../core/github/github_oauth_webview.dart';
import '../../../../core/github/github_repo_service.dart';
import '../../../../core/theme/velvet_colors.dart';
import '../../../../shared_widgets/glass_snackbar.dart';
import '../../../project_tracker/presentation/widgets/github_repo_import_sheet.dart';

/// GitHub connection card — OAuth / PAT / Username modes.
/// Shows connected profile + live repo list with descriptions on success.
class GitHubConnectionCard extends ConsumerStatefulWidget {
  const GitHubConnectionCard({super.key});

  @override
  ConsumerState<GitHubConnectionCard> createState() =>
      _GitHubConnectionCardState();
}

class _GitHubConnectionCardState extends ConsumerState<GitHubConnectionCard> {
  // ── Sign-in ────────────────────────────────────────────────────────────────

  Future<void> _signInWithGitHub() async {
    final authService = ref.read(gitHubAuthServiceProvider.notifier);
    final id = authService.clientId;

    if (id == null) {
      GlassSnackBar.show(
        context,
        'GitHub OAuth is not configured in .env. Contact the developer.',
      );
      return;
    }

    // Open in-app WebView OAuth sheet.
    final code = await GitHubOAuthSheet.show(context, clientId: id);
    if (!mounted) return;

    if (code == null) {
      authService.resetError();
      return;
    }

    final success = await authService.connectViaOAuthCode(code);
    if (!mounted) return;

    final state = ref.read(gitHubAuthServiceProvider);
    if (success) {
      GlassSnackBar.show(context, 'Signed in as @${state.login}');
      // Trigger repo load.
      unawaited(ref.read(gitHubRepoServiceProvider.notifier).loadRepos());
    } else {
      GlassSnackBar.show(
        context,
        state.errorMessage ?? 'GitHub sign-in failed.',
      );
    }
  }

  Future<void> _connectWithPat(String pat) async {
    final authService = ref.read(gitHubAuthServiceProvider.notifier);
    final success = await authService.connectWithPat(pat);
    if (!mounted) return;
    final state = ref.read(gitHubAuthServiceProvider);
    if (success) {
      GlassSnackBar.show(context, 'PAT connected as @${state.login}');
      unawaited(ref.read(gitHubRepoServiceProvider.notifier).loadRepos());
    } else {
      GlassSnackBar.show(
        context,
        state.errorMessage ?? 'PAT authentication failed.',
      );
    }
  }

  Future<void> _connectViaUsername(String username) async {
    final authService = ref.read(gitHubAuthServiceProvider.notifier);
    final success = await authService.connectViaUsername(username);
    if (!mounted) return;
    final state = ref.read(gitHubAuthServiceProvider);
    if (success) {
      GlassSnackBar.show(context, 'Public profile @${state.login} linked');
      unawaited(ref.read(gitHubRepoServiceProvider.notifier).loadRepos());
    } else {
      GlassSnackBar.show(
        context,
        state.errorMessage ?? 'Could not load GitHub profile.',
      );
    }
  }

  // ── Sign-out ───────────────────────────────────────────────────────────────

  Future<void> _signOut() async {
    final messenger = ScaffoldMessenger.of(context);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Sign out of GitHub?',
            style: TextStyle(fontWeight: FontWeight.bold)),
        content: const Text(
          'Your GitHub session will be cleared. You can sign back in anytime.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sign Out'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await ref.read(gitHubAuthServiceProvider.notifier).disconnect();
      ref.read(gitHubRepoServiceProvider.notifier).reset();
      GlassSnackBar.showFromMessenger(messenger, 'Signed out of GitHub');
    }
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(gitHubAuthServiceProvider);

    if (authState.isConnected && authState.login != null) {
      return _ConnectedView(
        authState: authState,
        onSignOut: _signOut,
      );
    }

    return _DisconnectedView(
      authState: authState,
      onSignIn: _signInWithGitHub,
      onConnectPat: _connectWithPat,
      onConnectUsername: _connectViaUsername,
    );
  }
}

// ─── Connected view ───────────────────────────────────────────────────────────

class _ConnectedView extends ConsumerWidget {
  const _ConnectedView({required this.authState, required this.onSignOut});

  final GitHubAuthState authState;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final repoState = ref.watch(gitHubRepoServiceProvider);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: VelvetColors.cardSurface(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.green.withValues(alpha: isDark ? 0.6 : 0.4),
          width: 1.4,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.green.withValues(alpha: 0.08),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Profile header
          Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                _GitHubAvatar(avatarUrl: authState.avatarUrl),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '@${authState.login}',
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 15,
                          color: VelvetColors.textPrimary(context),
                        ),
                      ),
                      if (authState.name != null &&
                          authState.name!.isNotEmpty) ...[
                        const SizedBox(height: 1),
                        Text(
                          authState.name!,
                          style: TextStyle(
                            fontSize: 12,
                            color: VelvetColors.textSecondary(context),
                          ),
                        ),
                      ],
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: const BoxDecoration(
                              color: Colors.green,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            authState.isPublicProfileOnly
                                ?'Public Only'
                                : 'Authenticated',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: authState.isPublicProfileOnly
                                  ? Colors.amber.shade600
                                  : Colors.green.shade600,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.redAccent,
                    side: BorderSide(
                        color: Colors.redAccent.withValues(alpha: 0.45)),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    textStyle: const TextStyle(fontSize: 12),
                  ),
                  onPressed: onSignOut,
                  icon: const Icon(Icons.logout_rounded, size: 14),
                  label: const Text('Sign Out'),
                ),
              ],
            ),
          ),

          // Stats row
          Padding(
            padding: const EdgeInsets.only(left: 18, right: 18, bottom: 14),
            child: Row(
              children: [
                _statChip(
                  context,
                  Icons.folder_rounded,
                  '${authState.publicRepos}',
                  'public',
                ),
                if (authState.privateRepos != null) ...[
                  const SizedBox(width: 8),
                  _statChip(
                    context,
                    Icons.lock_rounded,
                    '${authState.privateRepos}',
                    'private',
                  ),
                ],
                const Spacer(),
                // Refresh repos button
                IconButton(
                  onPressed: () => ref
                      .read(gitHubRepoServiceProvider.notifier)
                      .loadRepos(forceRefresh: true),
                  icon: Icon(
                    Icons.refresh_rounded,
                    size: 18,
                    color: VelvetColors.textSecondary(context),
                  ),
                  tooltip: 'Refresh repos',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
              ],
            ),
          ),

          // Divider
          Divider(
            height: 1,
            thickness: 0.5,
            color: isDark
                ? Colors.white.withValues(alpha: 0.08)
                : Colors.black.withValues(alpha: 0.06),
          ),

          // Repos section header
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 8),
            child: Row(
              children: [
                Icon(Icons.source_rounded,
                    size: 14, color: VelvetColors.textSecondary(context)),
                const SizedBox(width: 6),
                Text(
                  'Your Repositories',
                  style: GoogleFonts.ubuntu(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: VelvetColors.textSecondary(context),
                    letterSpacing: 0.3,
                  ),
                ),
                if (repoState.hasData) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: VelvetColors.periwinkle.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '${repoState.repos.length}',
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: VelvetColors.periwinkle,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),

          // Repo list
          if (repoState.isLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: VelvetColors.coralPeach,
                  ),
                ),
              ),
            )
          else if (repoState.status == GitHubRepoLoadStatus.error)
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 14),
              child: Text(
                repoState.errorMessage ?? 'Failed to load repositories.',
                style: const TextStyle(
                    fontSize: 12, color: Colors.redAccent),
              ),
            )
          else if (repoState.hasData)
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.only(bottom: 14),
              itemCount: repoState.repos.length > 20
                  ? 20
                  : repoState.repos.length, // cap display to 20
              separatorBuilder: (_, __) => Divider(
                height: 1,
                indent: 18,
                endIndent: 18,
                color: isDark
                    ? Colors.white.withValues(alpha: 0.05)
                    : Colors.black.withValues(alpha: 0.04),
              ),
              itemBuilder: (context, i) {
                final repo = repoState.repos[i];
                return _RepoTile(repo: repo);
              },
            )
          else
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 14),
              child: Text(
                'No repositories found.',
                style: TextStyle(
                  fontSize: 12,
                  color: VelvetColors.textSecondary(context),
                ),
              ),
            ),

          if (repoState.hasData && repoState.repos.length > 20)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Center(
                child: Text(
                  'Showing 20 of ${repoState.repos.length} repositories',
                  style: TextStyle(
                    fontSize: 11,
                    color: VelvetColors.textSecondary(context),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _statChip(
      BuildContext context, IconData icon, String value, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: VelvetColors.surface(context),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: VelvetColors.border(context)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: VelvetColors.textSecondary(context)),
          const SizedBox(width: 4),
          Text(
            '$value $label',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: VelvetColors.textPrimary(context),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Repo tile ───────────────────────────────────────────────────────────────

class _RepoTile extends StatelessWidget {
  const _RepoTile({required this.repo});
  final GitHubRepo repo;

  static const _languageColors = <String, Color>{
    'Dart': Color(0xFF00B4AB),
    'Python': Color(0xFF3572A5),
    'JavaScript': Color(0xFFF1E05A),
    'TypeScript': Color(0xFF2B7489),
    'Kotlin': Color(0xFFA97BFF),
    'Java': Color(0xFFB07219),
    'Swift': Color(0xFFFFAC45),
    'Go': Color(0xFF00ADD8),
    'Rust': Color(0xFFDEA584),
    'C++': Color(0xFFF34B7D),
    'Shell': Color(0xFF89E051),
    'HTML': Color(0xFFE34C26),
    'CSS': Color(0xFF563D7C),
  };

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final langColor =
        repo.language != null ? _languageColors[repo.language!] : null;

    return InkWell(
      onTap: () {
        HapticFeedback.selectionClick();
        GitHubRepoImportSheet.show(context, initialQuery: repo.name);
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Visibility badge
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(
                repo.isPrivate ? Icons.lock_rounded : Icons.public_rounded,
                size: 13,
                color: VelvetColors.textSecondary(context),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          repo.name,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: VelvetColors.textPrimary(context),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (repo.stars > 0) ...[
                        const SizedBox(width: 8),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.star_rounded,
                                size: 11,
                                color: isDark
                                    ? Colors.amber.shade300
                                    : Colors.amber.shade600),
                            const SizedBox(width: 2),
                            Text(
                              '${repo.stars}',
                              style: TextStyle(
                                fontSize: 11,
                                color: VelvetColors.textSecondary(context),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    repo.displayDescription,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: VelvetColors.textSecondary(context),
                      height: 1.35,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (repo.language != null) ...[
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: langColor ?? Colors.grey,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          repo.language!,
                          style: TextStyle(
                            fontSize: 10.5,
                            color: VelvetColors.textSecondary(context),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Disconnected view ───────────────────────────────────────────────────────

enum _GhAuthMode { oauth, pat, username }

class _DisconnectedView extends StatefulWidget {
  const _DisconnectedView({
    required this.authState,
    required this.onSignIn,
    required this.onConnectPat,
    required this.onConnectUsername,
  });

  final GitHubAuthState authState;
  final VoidCallback onSignIn;
  final Future<void> Function(String pat) onConnectPat;
  final Future<void> Function(String username) onConnectUsername;

  @override
  State<_DisconnectedView> createState() => _DisconnectedViewState();
}

class _DisconnectedViewState extends State<_DisconnectedView> {
  _GhAuthMode _mode = _GhAuthMode.oauth;
  final _patCtrl = TextEditingController();
  final _usernameCtrl = TextEditingController();
  bool _patObscure = true;
  bool _isBusy = false;

  @override
  void dispose() {
    _patCtrl.dispose();
    _usernameCtrl.dispose();
    super.dispose();
  }

  Future<void> _connectPat() async {
    final pat = _patCtrl.text.trim();
    if (pat.isEmpty) return;
    setState(() => _isBusy = true);
    await widget.onConnectPat(pat);
    if (mounted) setState(() => _isBusy = false);
  }

  Future<void> _connectUsername() async {
    final u = _usernameCtrl.text.trim();
    if (u.isEmpty) return;
    setState(() => _isBusy = true);
    await widget.onConnectUsername(u);
    if (mounted) setState(() => _isBusy = false);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isLoading = widget.authState.isLoading || _isBusy;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: VelvetColors.cardSurface(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: VelvetColors.border(context), width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF161B22) : Colors.black,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.2),
                    width: 1,
                  ),
                ),
                child: const Icon(Icons.code_rounded,
                    color: Colors.white, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'GitHub Sync',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 15,
                        color: VelvetColors.textPrimary(context),
                      ),
                    ),
                    Text(
                      'Connect via OAuth, PAT token, or public username',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: VelvetColors.textSecondary(context),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // ── Mode selector tabs ──
          Container(
            decoration: BoxDecoration(
              color: VelvetColors.surface(context),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: VelvetColors.border(context)),
            ),
            child: Row(
              children: _GhAuthMode.values.map((mode) {
                final selected = _mode == mode;
                final label = switch (mode) {
                  _GhAuthMode.oauth => 'OAuth',
                  _GhAuthMode.pat => 'PAT',
                  _GhAuthMode.username => 'Username',
                };
                final icon = switch (mode) {
                  _GhAuthMode.oauth => Icons.open_in_browser_rounded,
                  _GhAuthMode.pat => Icons.vpn_key_rounded,
                  _GhAuthMode.username => Icons.person_search_rounded,
                };
                return Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _mode = mode),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      margin: const EdgeInsets.all(3),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: selected
                            ? (isDark
                                ? const Color(0xFF238636)
                                : const Color(0xFF2EA043))
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(icon,
                              size: 14,
                              color: selected
                                  ? Colors.white
                                  : VelvetColors.textSecondary(context)),
                          const SizedBox(height: 2),
                          Text(
                            label,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: selected
                                  ? Colors.white
                                  : VelvetColors.textSecondary(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),

          // Error banner
          if (widget.authState.errorMessage != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.red.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
                border:
                    Border.all(color: Colors.red.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.error_outline_rounded,
                      color: Colors.redAccent, size: 15),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      widget.authState.errorMessage!,
                      style: const TextStyle(
                          fontSize: 11.5, color: Colors.redAccent),
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 14),

          // ── Mode-specific content ──
          if (_mode == _GhAuthMode.oauth) ...[
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: isDark
                      ? const Color(0xFF238636)
                      : const Color(0xFF2EA043),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  elevation: 0,
                ),
                onPressed: isLoading ? null : widget.onSignIn,
                icon: isLoading
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.login_rounded, size: 18),
                label: Text(
                  isLoading ? 'Signing in...' : 'Sign in with GitHub',
                  style: GoogleFonts.ubuntu(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Center(
              child: Text(
                'Opens GitHub login in a secure in-app browser',
                style: TextStyle(
                  fontSize: 10.5,
                  color: VelvetColors.textSecondary(context),
                ),
              ),
            ),
          ] else if (_mode == _GhAuthMode.pat) ...[
            TextField(
              controller: _patCtrl,
              obscureText: _patObscure,
              style: TextStyle(
                fontSize: 13,
                color: VelvetColors.textPrimary(context),
                fontFamily: 'monospace',
              ),
              decoration: InputDecoration(
                hintText: 'ghp_xxxxxxxxxxxxxxxxxxxx',
                hintStyle: TextStyle(
                  fontSize: 12,
                  color: VelvetColors.textSecondary(context),
                ),
                prefixIcon: Icon(Icons.vpn_key_rounded,
                    size: 16, color: VelvetColors.textSecondary(context)),
                suffixIcon: IconButton(
                  icon: Icon(
                    _patObscure
                        ? Icons.visibility_rounded
                        : Icons.visibility_off_rounded,
                    size: 16,
                    color: VelvetColors.textSecondary(context),
                  ),
                  onPressed: () =>
                      setState(() => _patObscure = !_patObscure),
                ),
                filled: true,
                fillColor: VelvetColors.surface(context),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: VelvetColors.border(context)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: VelvetColors.border(context)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFF238636)),
                ),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: isDark
                      ? const Color(0xFF238636)
                      : const Color(0xFF2EA043),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  elevation: 0,
                ),
                onPressed: isLoading ? null : _connectPat,
                icon: isLoading
                    ? const SizedBox(
                        width: 15,
                        height: 15,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.link_rounded, size: 17),
                label: Text(
                  isLoading ? 'Connecting...' : 'Connect with PAT',
                  style: GoogleFonts.ubuntu(
                    fontWeight: FontWeight.bold,
                    fontSize: 13.5,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Generate at github.com → Settings → Developer settings → Personal access tokens',
              style: TextStyle(
                fontSize: 10,
                color: VelvetColors.textSecondary(context),
              ),
            ),
          ] else ...[
            TextField(
              controller: _usernameCtrl,
              style: TextStyle(
                fontSize: 13,
                color: VelvetColors.textPrimary(context),
              ),
              decoration: InputDecoration(
                hintText: 'your-github-username or profile URL',
                hintStyle: TextStyle(
                  fontSize: 12,
                  color: VelvetColors.textSecondary(context),
                ),
                prefixIcon: Icon(Icons.alternate_email_rounded,
                    size: 16, color: VelvetColors.textSecondary(context)),
                filled: true,
                fillColor: VelvetColors.surface(context),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: VelvetColors.border(context)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: VelvetColors.border(context)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFF58A6FF)),
                ),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: isDark
                      ? const Color(0xFF1F6FEB)
                      : const Color(0xFF0969DA),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  elevation: 0,
                ),
                onPressed: isLoading ? null : _connectUsername,
                icon: isLoading
                    ? const SizedBox(
                        width: 15,
                        height: 15,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.person_search_rounded, size: 17),
                label: Text(
                  isLoading ? 'Loading...' : 'View Public Profile',
                  style: GoogleFonts.ubuntu(
                    fontWeight: FontWeight.bold,
                    fontSize: 13.5,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(Icons.info_outline_rounded,
                    size: 11,
                    color: VelvetColors.textSecondary(context)),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    'Public repos only · No token required',
                    style: TextStyle(
                      fontSize: 10,
                      color: VelvetColors.textSecondary(context),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

// ─── Avatar widget ────────────────────────────────────────────────────────────

class _GitHubAvatar extends StatelessWidget {
  const _GitHubAvatar({this.avatarUrl});
  final String? avatarUrl;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        color: Colors.black,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.2),
          width: 1,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: avatarUrl != null && avatarUrl!.isNotEmpty
            ? Image.network(
                avatarUrl!,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const Icon(
                  Icons.code_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              )
            : const Icon(Icons.code_rounded, color: Colors.white, size: 20),
      ),
    );
  }
}
