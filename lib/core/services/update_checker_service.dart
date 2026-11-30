import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../theme/velvet_colors.dart';

class UpdateInfo {
  final String currentVersion;
  final String latestVersion;
  final String title;
  final String releaseNotes;
  final String downloadUrl;
  final bool isUpdateAvailable;
  final bool hasApkAsset;
  final DateTime? releaseDate;

  const UpdateInfo({
    required this.currentVersion,
    required this.latestVersion,
    required this.title,
    required this.releaseNotes,
    required this.downloadUrl,
    required this.isUpdateAvailable,
    this.hasApkAsset = false,
    this.releaseDate,
  });
}

final updateCheckerServiceProvider = Provider<UpdateCheckerService>((ref) {
  return UpdateCheckerService(ref);
});

class UpdateCheckerService {
  static const String _repoOwner = 'Naveen-21-Cyber';
  static const String _repoName = 'Pariyojana-Mobile-App-';
  static const String _lastNotifiedVersionKey = 'last_notified_update_version';

  final Dio _dio;
  final FlutterSecureStorage _storage;

  UpdateCheckerService(Ref _)
      : _dio = Dio(BaseOptions(
          connectTimeout: const Duration(seconds: 8),
          receiveTimeout: const Duration(seconds: 30),
          headers: {'Accept': 'application/vnd.github.v3+json'},
        )),
        _storage = const FlutterSecureStorage();

  /// Returns the live app version from pubspec.yaml (via package_info_plus).
  static Future<String> currentAppVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (info.version.isNotEmpty) return info.version;
    } catch (_) {}
    return '1.0.0';
  }

  /// Check GitHub Releases API for the latest published version.
  Future<UpdateInfo?> checkForUpdate({bool notifyUserIfAvailable = true}) async {
    final appVersion = await currentAppVersion();
    try {
      final customRepo = await _storage.read(key: 'custom_update_repo');
      final repoPath = (customRepo != null && customRepo.contains('/'))
          ? customRepo.trim()
          : '$_repoOwner/$_repoName';

      final response = await _dio.get<Map<String, dynamic>>(
        'https://api.github.com/repos/$repoPath/releases/latest',
      );

      if (response.statusCode == 200 && response.data != null) {
        final data = response.data!;
        final tagName = (data['tag_name'] as String? ?? '').replaceAll('v', '').trim();
        final name = (data['name'] as String? ?? 'New Update Available').trim();
        final body = (data['body'] as String? ?? 'Performance improvements and bug fixes.').trim();
        final htmlUrl = (data['html_url'] as String? ?? 'https://github.com/$_repoOwner/$_repoName/releases').trim();
        final publishedAtStr = data['published_at'] as String?;
        final publishedAt = publishedAtStr != null ? DateTime.tryParse(publishedAtStr) : null;

        final isAvailable = _compareVersions(tagName, appVersion) > 0;

        final updateInfo = UpdateInfo(
          currentVersion: appVersion,
          latestVersion: tagName.isNotEmpty ? tagName : appVersion,
          title: name,
          releaseNotes: body,
          downloadUrl: htmlUrl,
          isUpdateAvailable: isAvailable,
          hasApkAsset: false,
          releaseDate: publishedAt,
        );

        if (isAvailable && notifyUserIfAvailable) {
          final lastNotified = await _storage.read(key: _lastNotifiedVersionKey);
          if (lastNotified != tagName) {
            await _storage.write(key: _lastNotifiedVersionKey, value: tagName);
            await _dispatchUpdateNotification(updateInfo);
          }
        }

        return updateInfo;
      }
    } catch (e) {
      debugPrint('UpdateCheckerService: GitHub API check failed ($e). Using pubspec fallback.');
      try {
        final rawResponse = await _dio.get<String>(
          'https://raw.githubusercontent.com/$_repoOwner/$_repoName/main/pubspec.yaml',
          options: Options(responseType: ResponseType.plain),
        );
        if (rawResponse.statusCode == 200 && rawResponse.data != null) {
          final match = RegExp(r'version:\s*([0-9]+\.[0-9]+\.[0-9]+)').firstMatch(rawResponse.data!);
          if (match != null) {
            final latestVer = match.group(1)!;
            final isAvailable = _compareVersions(latestVer, appVersion) > 0;
            final updateInfo = UpdateInfo(
              currentVersion: appVersion,
              latestVersion: latestVer,
              title: 'Pariyojana v$latestVer Available',
              releaseNotes: 'Performance improvements, stability upgrades, and bug fixes.',
              downloadUrl: 'https://play.google.com/store/apps/details?id=com.navii.pariyojana',
              isUpdateAvailable: isAvailable,
              hasApkAsset: false,
              releaseDate: DateTime.now(),
            );
            if (isAvailable && notifyUserIfAvailable) {
              final lastNotified = await _storage.read(key: _lastNotifiedVersionKey);
              if (lastNotified != latestVer) {
                await _storage.write(key: _lastNotifiedVersionKey, value: latestVer);
                await _dispatchUpdateNotification(updateInfo);
              }
            }
            return updateInfo;
          }
        }
      } catch (rawErr) {
        debugPrint('UpdateCheckerService: pubspec fallback failed ($rawErr)');
      }
    }
    return UpdateInfo(
      currentVersion: appVersion,
      latestVersion: appVersion,
      title: 'Up to Date',
      releaseNotes: 'You are running the latest version of Pariyojana (v$appVersion).',
      downloadUrl: 'https://play.google.com/store/apps/details?id=com.navii.pariyojana',
      isUpdateAvailable: false,
    );
  }

  /// Update notification via system push is disabled — the in-app banner on
  /// app open is sufficient and doesn't spam on reinstall.
  /// This method is intentionally left as a no-op.
  Future<void> _dispatchUpdateNotification(UpdateInfo info) async {
    // No-op: in-app update banner handles user communication.
    // System notifications were firing on every reinstall because
    // flutter_secure_storage (lastNotifiedVersionKey) is wiped on uninstall.
    debugPrint('UpdateCheckerService: update available (v${info.latestVersion}) — in-app banner only.');
  }

  /// Compares two semver strings: returns 1 if v1 > v2, -1 if v1 < v2, 0 if equal.
  int _compareVersions(String v1, String v2) {
    if (v1.isEmpty || v2.isEmpty) return 0;
    final parts1 = v1.split('.').map((e) => int.tryParse(RegExp(r'\d+').stringMatch(e) ?? '0') ?? 0).toList();
    final parts2 = v2.split('.').map((e) => int.tryParse(RegExp(r'\d+').stringMatch(e) ?? '0') ?? 0).toList();
    while (parts1.length < 3) { parts1.add(0); }
    while (parts2.length < 3) { parts2.add(0); }
    for (var i = 0; i < 3; i++) {
      if (parts1[i] > parts2[i]) return 1;
      if (parts1[i] < parts2[i]) return -1;
    }
    return 0;
  }

  /// Opens the Play Store listing for the app update.
  static Future<void> downloadAndInstall(BuildContext context, UpdateInfo info) async {
    if (!context.mounted) return;
    const playStoreUrl = 'https://play.google.com/store/apps/details?id=com.navii.pariyojana';
    final uri = Uri.parse(playStoreUrl);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  /// Displays the in-app Update Prompt Dialog.
  static void showUpdateDialog(BuildContext context, UpdateInfo info) {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (dialogCtx) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: VelvetColors.cardSurface(context),
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: VelvetColors.coralPeach.withValues(alpha: 0.4), width: 1.5),
              boxShadow: [
                BoxShadow(
                  color: VelvetColors.coralPeach.withValues(alpha: 0.15),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Header ─────────────────────────────────────────────
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: info.isUpdateAvailable
                              ? [VelvetColors.coralPeach, VelvetColors.coralPeach.withValues(alpha: 0.7)]
                              : [VelvetColors.mint, VelvetColors.mint.withValues(alpha: 0.7)],
                        ),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Icon(
                        info.isUpdateAvailable
                            ? Icons.system_update_alt_rounded
                            : Icons.check_circle_outline_rounded,
                        color: Colors.white,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                info.isUpdateAvailable ? 'Update Available' : 'Pariyojana Up to Date',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: VelvetColors.textPrimary(context),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: (info.isUpdateAvailable ? VelvetColors.coralPeach : VelvetColors.mint)
                                      .withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  'v${info.latestVersion}',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: info.isUpdateAvailable ? VelvetColors.coralPeach : VelvetColors.mint,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            info.isUpdateAvailable
                                ? 'Current: v${info.currentVersion}'
                                : 'You are running the latest official build',
                            style: TextStyle(fontSize: 11, color: VelvetColors.textSecondary(context)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // ── Release title ───────────────────────────────────────
                Text(
                  info.title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: VelvetColors.textPrimary(context),
                  ),
                ),
                const SizedBox(height: 8),

                // ── Release notes ───────────────────────────────────────
                Container(
                  constraints: const BoxConstraints(maxHeight: 160),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: VelvetColors.inputFill(context),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: VelvetColors.border(context)),
                  ),
                  child: SingleChildScrollView(
                    child: Text(
                      info.releaseNotes.isNotEmpty
                          ? info.releaseNotes
                          : '• Latest security hardening and engine optimizations.\n'
                              '• Offline-first SQLite performance enhancements.\n'
                              '• UI polish and bug fixes.',
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.5,
                        color: VelvetColors.textSecondary(context),
                      ),
                    ),
                  ),
                ),

                // ── Play Store badge ────────────────────────────────────
                if (info.isUpdateAvailable) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: VelvetColors.coralPeach.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: VelvetColors.coralPeach.withValues(alpha: 0.3)),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.store_rounded, size: 14, color: VelvetColors.coralPeach),
                        SizedBox(width: 4),
                        Text(
                          'Update via Google Play Store',
                          style: TextStyle(
                            fontSize: 11,
                            color: VelvetColors.coralPeach,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 20),

                // ── Action buttons ──────────────────────────────────────
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          side: BorderSide(color: VelvetColors.border(context)),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        onPressed: () => Navigator.pop(dialogCtx),
                        child: Text(
                          'Later',
                          style: TextStyle(
                            color: VelvetColors.textSecondary(context),
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: info.isUpdateAvailable ? VelvetColors.coralPeach : VelvetColors.mint,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          elevation: 3,
                        ),
                        icon: Icon(
                          info.isUpdateAvailable ? Icons.store_rounded : Icons.refresh_rounded,
                          size: 18,
                        ),
                        label: Text(
                          info.isUpdateAvailable ?'Update on Play Store' : 'Check Again',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        onPressed: () async {
                          Navigator.pop(dialogCtx);
                          if (context.mounted) {
                            await downloadAndInstall(context, info);
                          }
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
// Google Play handles all app updates. OTA APK install removed for compliance.
