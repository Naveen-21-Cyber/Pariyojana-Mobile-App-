import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:drift/drift.dart' as drift;
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../core/database/database.dart';
import '../../../../core/github/github_auth_service.dart';
import '../../../../core/security/auth_service.dart';
import '../../../../core/theme/velvet_colors.dart';
import '../../../../shared_widgets/glass_snackbar.dart';
import '../providers/project_provider.dart';

class GitHubRepoImportSheet extends ConsumerStatefulWidget {
  const GitHubRepoImportSheet({super.key, this.initialQuery});

  final String? initialQuery;

  static Future<void> show(BuildContext context, {String? initialQuery}) {
    return showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => GitHubRepoImportSheet(initialQuery: initialQuery),
    );
  }

  @override
  ConsumerState<GitHubRepoImportSheet> createState() =>
      _GitHubRepoImportSheetState();
}

class _GitHubRepoImportSheetState
    extends ConsumerState<GitHubRepoImportSheet> {
  bool _isLoading = true;
  String? _error;
  List<Map<String, dynamic>> _repos = [];
  final Set<int> _importedRepoIds = {};
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  String? _activeToken;

  @override
  void initState() {
    super.initState();
    if (widget.initialQuery != null && widget.initialQuery!.isNotEmpty) {
      _searchQuery = widget.initialQuery!.toLowerCase();
      _searchCtrl.text = widget.initialQuery!;
    }
    _fetchRepos();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _fetchRepos() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    final storage = ref.read(secureStorageProvider);
    var token = await storage.readSetting('velvet_github_token');
    if (token == null || token.isEmpty) {
      token = await storage.readSetting('velvet_github_pat');
    }
    final login = (await storage.readSetting('velvet_github_login') ?? '').trim();

    _activeToken = (token != null && token.trim().isNotEmpty) ? token.trim() : null;

    if (_activeToken == null && login.isEmpty) {
      if (mounted) {
        setState(() {
          _error = 'NOT_CONNECTED';
          _isLoading = false;
        });
      }
      return;
    }

    try {
      final uri = _activeToken != null
          ? Uri.parse('https://api.github.com/user/repos?sort=updated&per_page=50')
          : Uri.parse('https://api.github.com/users/${Uri.encodeComponent(login)}/repos?sort=updated&per_page=50');
      final response = await http.get(
        uri,
        headers: {
          if (_activeToken != null) 'Authorization': 'Bearer $_activeToken',
          'Accept': 'application/vnd.github+json',
          'User-Agent': 'Pariyojana-App',
        },
      ).timeout(const Duration(seconds: 12));

      if (!mounted) return;

      if (response.statusCode == 200) {
        final List<dynamic> list = json.decode(response.body);
        setState(() {
          _repos = list.cast<Map<String, dynamic>>();
          _isLoading = false;
        });
      } else if (response.statusCode == 401) {
        setState(() {
          _error = 'GitHub access token expired or invalid. Please reconnect your account.';
          _isLoading = false;
        });
      } else {
        setState(() {
          _error = 'GitHub Error (${response.statusCode}): ${response.reasonPhrase}';
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Network error fetching repos: ${e.toString().split(':').first}';
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _importRepo(Map<String, dynamic> repoData) async {
    final int repoId = repoData['id'] as int;
    final String name = repoData['name'] as String? ?? 'Untitled Repo';
    final String? description = repoData['description'] as String?;
    final String? language = repoData['language'] as String?;
    final String htmlUrl = repoData['html_url'] as String? ?? '';
    final String fullName = repoData['full_name'] as String? ?? '';

    String? readmeExcerpt;
    if (_activeToken != null && fullName.isNotEmpty) {
      try {
        final readmeRes = await http.get(
          Uri.parse('https://api.github.com/repos/$fullName/readme'),
          headers: {
            'Authorization': 'token ${_activeToken!.trim()}',
            'Accept': 'application/vnd.github.raw+json',
          },
        ).timeout(const Duration(seconds: 4));
        if (readmeRes.statusCode == 200 && readmeRes.body.trim().isNotEmpty) {
          final body = readmeRes.body.trim();
          readmeExcerpt = body.length > 2000 ? '${body.substring(0, 2000)}\n\n[... truncated]' : body;
        }
      } catch (_) {}
    }

    final projectRepo = ref.read(projectRepositoryProvider);

    final notesText = StringBuffer();
    notesText.writeln('GitHub Repository: $htmlUrl');
    if (readmeExcerpt != null && readmeExcerpt.isNotEmpty) {
      notesText.writeln('\n--- README Preview ---\n$readmeExcerpt');
    }

    await projectRepo.insertProject(
      ProjectsCompanion.insert(
        name: name,
        description: drift.Value(description ?? 'Imported from GitHub remote repository: $fullName'),
        status: 'Active',
        priority: 'MEDIUM',
        techStack: drift.Value(language),
        notes: drift.Value(notesText.toString().trim()),
      ),
    );

    setState(() {
      _importedRepoIds.add(repoId);
    });

    if (mounted) {
      GlassSnackBar.show(context, 'Imported"$name"as an active project!');
    }
  }

  Future<void> _importPublicRepoDirectly(String input) async {
    if (input.isEmpty) return;
    String clean = input.replaceAll('https://github.com/', '').replaceAll('http://github.com/', '').trim();
    if (clean.endsWith('/')) clean = clean.substring(0, clean.length - 1);
    if (!clean.contains('/')) {
      GlassSnackBar.show(context, 'Please enter valid format: owner/repository');
      return;
    }

    setState(() => _isLoading = true);
    try {
      final res = await http.get(
        Uri.parse('https://api.github.com/repos/$clean'),
        headers: {'Accept': 'application/vnd.github.v3+json'},
      ).timeout(const Duration(seconds: 10));

      if (!mounted) return;
      if (res.statusCode == 200) {
        final Map<String, dynamic> repoData = json.decode(res.body);
        await _importRepo(repoData);
        if (!mounted) return;
        Navigator.of(context).pop();
      } else {
        setState(() => _isLoading = false);
        GlassSnackBar.show(context, 'Repository not found (${res.statusCode})');
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      GlassSnackBar.show(context, 'Error importing: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final gitHubState = ref.watch(gitHubAuthServiceProvider);

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.88,
      ),
      decoration: BoxDecoration(
        color: VelvetColors.surface(context),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border.all(color: VelvetColors.border(context)),
      ),
      child: Column(
        children: [
          // Drag handle
          Container(
            margin: const EdgeInsets.only(top: 12, bottom: 8),
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: VelvetColors.textSecondary(context).withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          // Title
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.black,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.download_rounded, color: Colors.white, size: 18),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            'Import from GitHub',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                              color: VelvetColors.textPrimary(context),
                            ),
                          ),
                          if (gitHubState.login != null && gitHubState.login!.isNotEmpty) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: VelvetColors.mint.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                '@${gitHubState.login}',
                                style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: VelvetColors.mint),
                              ),
                            ),
                          ],
                        ],
                      ),
                      Text(
                        'Select any remote repository to import as an active project',
                        style: TextStyle(
                          fontSize: 11,
                          color: VelvetColors.textSecondary(context),
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: Icon(Icons.refresh_rounded, color: VelvetColors.textSecondary(context)),
                  onPressed: _fetchRepos,
                ),
              ],
            ),
          ),

          if (_error != 'NOT_CONNECTED' && _repos.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Container(
                height: 40,
                decoration: BoxDecoration(
                  color: VelvetColors.cardSurface(context),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: VelvetColors.border(context)),
                ),
                child: TextField(
                  controller: _searchCtrl,
                  style: TextStyle(fontSize: 13, color: VelvetColors.textPrimary(context)),
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search_rounded, size: 18, color: VelvetColors.coralPeach),
                    hintText: 'Search repositories...',
                    hintStyle: TextStyle(fontSize: 12, color: VelvetColors.textSecondary(context)),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 10),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.close_rounded, size: 16),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() => _searchQuery = '');
                            },
                          )
                        : null,
                  ),
                  onChanged: (v) => setState(() => _searchQuery = v.trim().toLowerCase()),
                ),
              ),
            ),
          ],

          const Divider(height: 1),
          // Content
          Expanded(
            child: _buildBody(context),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_isLoading) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(
              strokeWidth: 2.5,
              valueColor: AlwaysStoppedAnimation<Color>(VelvetColors.coralPeach),
            ),
            const SizedBox(height: 12),
            Text(
              'Connecting & loading GitHub repositories...',
              style: TextStyle(fontSize: 12, color: VelvetColors.textSecondary(context)),
            ),
          ],
        ),
      );
    }

    if (_error == 'NOT_CONNECTED') {
      final publicRepoCtrl = TextEditingController();
      return SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: VelvetColors.cardSurface(context),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: VelvetColors.border(context)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: VelvetColors.coralPeach.withValues(alpha: 0.15),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.flash_on_rounded, color: VelvetColors.coralPeach, size: 20),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Quick On-Device Import',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                                color: VelvetColors.textPrimary(context),
                              ),
                            ),
                            Text(
                              'Import any public repository directly on-device — no browser needed.',
                              style: TextStyle(fontSize: 11, color: VelvetColors.textSecondary(context)),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: publicRepoCtrl,
                    style: TextStyle(fontSize: 13, color: VelvetColors.textPrimary(context)),
                    decoration: InputDecoration(
                      hintText: 'e.g. flutter/flutter or user/repo',
                      hintStyle: TextStyle(fontSize: 12, color: VelvetColors.textSecondary(context)),
                      filled: true,
                      fillColor: VelvetColors.surface(context),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: VelvetColors.border(context)),
                      ),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: VelvetColors.coralPeach,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        elevation: 0,
                      ),
                      icon: const Icon(Icons.download_rounded, size: 16),
                      label: const Text('Import Directly On Device', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
                      onPressed: () => _importPublicRepoDirectly(publicRepoCtrl.text.trim()),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            // GitHub OAuth connect prompt — no more raw PAT input
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: VelvetColors.cardSurface(context),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: const Color(0xFF238636).withValues(alpha: 0.4),
                  width: 1.2,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: const BoxDecoration(
                          color: Color(0xFF238636),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.login_rounded, color: Colors.white, size: 20),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Connect GitHub Account',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                                color: VelvetColors.textPrimary(context),
                              ),
                            ),
                            Text(
                              'Sign in once via OAuth to load all your private & public repos securely.',
                              style: TextStyle(fontSize: 11, color: VelvetColors.textSecondary(context)),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF238636),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        elevation: 0,
                      ),
                      icon: const Icon(Icons.settings_rounded, size: 16),
                      label: const Text('Go to Settings → GitHub', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
                      onPressed: () {
                        final router = GoRouter.of(context);
                        Navigator.of(context).pop();
                        // Navigate directly to Settings -> Accounts & Integrations (GitHub)
                        router.push('/settings?section=github');
                      },
                    ),
                  ),
                  const SizedBox(height: 8),
                  Center(
                    child: Text(
                      'Connect via OAuth, Personal Access Token, or public username',
                      style: TextStyle(fontSize: 10.5, color: VelvetColors.textSecondary(context), fontStyle: FontStyle.italic),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.all(24.0),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.warning_amber_rounded, size: 40, color: Colors.amber),
              const SizedBox(height: 12),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: VelvetColors.textPrimary(context)),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: VelvetColors.coralPeach,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: _fetchRepos,
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    final filteredRepos = _searchQuery.isEmpty
        ? _repos
        : _repos.where((r) {
            final name = (r['name'] as String? ?? '').toLowerCase();
            final desc = (r['description'] as String? ?? '').toLowerCase();
            final lang = (r['language'] as String? ?? '').toLowerCase();
            return name.contains(_searchQuery) || desc.contains(_searchQuery) || lang.contains(_searchQuery);
          }).toList();

    if (filteredRepos.isEmpty) {
      return Center(
        child: Text(
          _searchQuery.isEmpty ? 'No repositories found on this account.' : 'No repositories match "$_searchQuery".',
          style: TextStyle(color: VelvetColors.textSecondary(context)),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: filteredRepos.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final repo = filteredRepos[index];
        final int id = repo['id'] as int;
        final String name = repo['name'] as String? ?? 'Repo';
        final String? desc = repo['description'] as String?;
        final String? lang = repo['language'] as String?;
        final int stars = (repo['stargazers_count'] as int?) ?? 0;
        final int forks = (repo['forks_count'] as int?) ?? 0;
        final bool isPrivate = repo['private'] as bool? ?? false;
        final String htmlUrl = repo['html_url'] as String? ?? '';
        final bool isImported = _importedRepoIds.contains(id);

        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: VelvetColors.cardSurface(context),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: VelvetColors.border(context)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              color: VelvetColors.textPrimary(context),
                            ),
                          ),
                        ),
                        if (isPrivate) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.amber.shade700.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.lock_rounded, size: 10, color: Colors.amber.shade700),
                                const SizedBox(width: 3),
                                Text(
                                  'Private',
                                  style: TextStyle(fontSize: 9, color: Colors.amber.shade700, fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (desc != null && desc.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        desc,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11, color: VelvetColors.textSecondary(context)),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        if (lang != null) ...[
                          Flexible(
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: VelvetColors.coralPeach.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                lang,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: VelvetColors.coralPeach),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                        Icon(Icons.star_rounded, size: 13, color: Colors.amber.shade600),
                        const SizedBox(width: 3),
                        Text(
                          '$stars',
                          style: TextStyle(fontSize: 11, color: VelvetColors.textSecondary(context)),
                        ),
                        const SizedBox(width: 8),
                        Icon(Icons.call_split_rounded, size: 13, color: VelvetColors.textSecondary(context)),
                        const SizedBox(width: 3),
                        Text(
                          '$forks',
                          style: TextStyle(fontSize: 11, color: VelvetColors.textSecondary(context)),
                        ),
                        if (htmlUrl.isNotEmpty) ...[
                          const Spacer(),
                          IconButton(
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            icon: const Icon(Icons.open_in_new_rounded, size: 14),
                            color: VelvetColors.textSecondary(context),
                            tooltip: 'Open in GitHub',
                            onPressed: () {
                              final uri = Uri.tryParse(htmlUrl);
                              if (uri != null && (uri.scheme == 'https' || uri.scheme == 'http')) {
                                launchUrl(uri, mode: LaunchMode.externalApplication).catchError((_) => false);
                              }
                            },
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: isImported ? Colors.green : VelvetColors.coralPeach,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                ),
                onPressed: isImported ? null : () => _importRepo(repo),
                icon: Icon(isImported ? Icons.check_rounded : Icons.add_rounded, size: 16),
                label: Text(
                  isImported ? 'Imported' : 'Import',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
