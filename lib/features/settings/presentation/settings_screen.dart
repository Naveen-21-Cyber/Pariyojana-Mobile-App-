import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:local_auth/local_auth.dart';
import '../../../../core/theme/app_logo_provider.dart';
import '../../../../core/theme/font_provider.dart' hide secureStorageProvider;
import '../../../../core/providers/feature_toggles_provider.dart';
import '../../../core/theme/velvet_colors.dart';
import '../../../core/security/auth_service.dart';
import '../../../core/i18n/app_translation.dart';
import '../../../shared_widgets/clay_card.dart';
import '../../../shared_widgets/glass_section_header.dart';
import '../../../shared_widgets/app_introduction_sheet.dart';
import 'package:velvet/core/sounds/sound_service.dart';
import '../../../core/haptics/haptic_service.dart';
import '../../../core/notifications/notification_service.dart';
import '../../../core/notifications/notification_scheduler.dart';
import '../../project_tracker/presentation/providers/project_provider.dart';
import '../../research_tracker/presentation/providers/research_provider.dart';
import '../../job_tracker/presentation/providers/job_provider.dart';
import 'package:velvet/core/backup/google_backup_service.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/security/security_sanitizer.dart';
import '../../../../shared_widgets/glass_snackbar.dart';
import '../../../shared_widgets/gita_shloka_dialog.dart';
import '../../../shared_widgets/whats_new_dialog.dart';
import '../../../shared_widgets/idea_vault_tour.dart';
import '../../../shared_widgets/tab_tour.dart';
import '../../../shared_widgets/inspiration_orbit_sheet.dart';
import 'package:home_widget/home_widget.dart';
import '../../../../core/home_widget/home_widget_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'widgets/github_connection_card.dart';
import 'widgets/ai_keys_byok_card.dart';
import '../../../core/github/github_auth_service.dart';
import '../../../shared_widgets/pariyojana_blueprint_header.dart';
import '../../../shared_widgets/help_pariyojana_grow_badge.dart';
import '../../../../core/profile/user_profile_provider.dart';
import '../../../shared_widgets/anti_forensics_dialog.dart';
import '../../../shared_widgets/feature_explainer_sheet.dart';
import '../../../../core/services/update_checker_service.dart';
import '../../../../core/services/play_inline_install_service.dart';
import '../../../shared_widgets/form_submit_feedback_modal.dart';
import 'widgets/widget_preview_helpers.dart';
import '../../../../core/notifications/daily_progress_service.dart';
import 'package:drift/drift.dart' as drift;
import '../../../../core/database/database.dart';
import '../../../../core/security/drm_security_service.dart';
import '../../../../core/rewards/pre_register_reward_service.dart';
import '../../../shared_widgets/pre_register_reward_dialog.dart';
import '../../../shared_widgets/app_lottie.dart';
import '../../../../core/gdpr/data_erasure_service.dart';
import 'package:intl/intl.dart';
import '../../../../core/backup/database_restore_service.dart';
import '../../idea_vault/presentation/providers/idea_provider.dart';
import '../../sovereign_vault/presentation/sovereign_vault_providers.dart';
import '../../../../core/notifications/lockscreen_privacy_service.dart';
import '../../../../core/notifications/notification_logger.dart';
import '../../../../core/services/system_integration_service.dart';
import '../../streak/data/streak_emergency_service.dart';
import '../../../shared_widgets/workflow_journey_modal.dart';
import '../../../shared_widgets/shortcuts_cheat_sheet_modal.dart';
import '../../../../core/demo/demo_workspace_service.dart';
import '../../../shared_widgets/professional_icon.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key, this.initialSection});

  final String? initialSection;

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _biometricsEnabled = false;
  bool _masterNotifications = true;
  bool _notificationSounds = true;
  bool _dailyProgressNotif = true;
  bool _lockscreenPrivacyMode = false;
  bool _streakEmergencyEnabled = true;
  bool _notifyIdea = true;
  bool _notifyProject = true;
  bool _notifyPaper = true;
  bool _notifyJob = true;
  int _startHour = 9;
  int _endHour = 22;
  bool _isLoading = false;
  bool _isGoogleSignedIn = false;
  String? _googleUserEmail;
  bool _settingsBiometricsEnabled = false;
  bool _isSettingsLocked = false;
  bool _settingsAuthInFlight = false;
  bool _settingsUnlockedThisVisit = false;
  bool _googleSyncLoading = false;
  bool _localBackupLoading = false;
  bool _isAutoRestoring = false;
  /// Master haptic toggle — mirrors `haptics_enabled` SharedPref.
  bool _hapticsEnabled = true;
  // Exact time for single daily reminder (only used when _dailyNotifFrequency == 1)
  int _exactReminderHour = 9;
  int _exactReminderMinute = 0;

  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  String _selectedCategory = 'All';

  final List<String> _categories = [
    'All',
    'Inspired Orbit',
    'AI & Models',
    'Security',
    'Appearance',
    'Notifications',
    'GitHub',
    'Backup',
    'Developer',
  ];

  bool _sectionMatches(String category, List<String> keywords) {
    if (_selectedCategory != 'All') {
      if (_selectedCategory == 'Inspired Orbit') {
        if (category != 'orbit') return false;
      } else if (_selectedCategory == 'AI & Models') {
        final matches = category == 'ai' || keywords.any((k) => ['ai', 'key', 'byok', 'models', 'model'].contains(k.toLowerCase()));
        if (!matches) return false;
      } else if (_selectedCategory == 'Security') {
        final matches = category == 'security' || keywords.any((k) => ['security', 'privacy', 'biometric', 'pin', 'lock', 'vault', 'encryption'].contains(k.toLowerCase()));
        if (!matches) return false;
      } else if (_selectedCategory == 'Appearance') {
        final matches = category == 'appearance' || keywords.any((k) => ['appearance', 'theme', 'accent', 'dark', 'light', 'font', 'glyph', 'typography'].contains(k.toLowerCase()));
        if (!matches) return false;
      } else if (_selectedCategory == 'Notifications') {
        final matches = category == 'notifications' || keywords.any((k) => ['notifications', 'notification', 'reminder', 'schedule', 'alerts'].contains(k.toLowerCase()));
        if (!matches) return false;
      } else if (_selectedCategory == 'GitHub') {
        final matches = category == 'github' || keywords.any((k) => ['github', 'repo', 'commits'].contains(k.toLowerCase()));
        if (!matches) return false;
      } else if (_selectedCategory == 'Backup') {
        final matches = category == 'backup' || keywords.any((k) => ['backup', 'cloud', 'sync', 'google', 'drive'].contains(k.toLowerCase()));
        if (!matches) return false;
      } else if (_selectedCategory == 'Developer') {
        final matches = category == 'developer' || keywords.any((k) => ['developer', 'sandbox', 'tools', 'fps', 'hz'].contains(k.toLowerCase()));
        if (!matches) return false;
      }
    }
    if (_searchQuery.isEmpty) return true;
    final q = _searchQuery.toLowerCase();
    return keywords.any((k) => k.toLowerCase().contains(q));
  }

  @override
  void initState() {
    super.initState();
    final prefs = ref.read(sharedPreferencesProvider);
    if (prefs.getBool('velvet_settings_biometrics_enabled') == true) {
      _isSettingsLocked = true;
    }
    // Seed biometric toggle from SharedPrefs cache synchronously so
    // the Switch shows the correct state before the async load finishes.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final cachedBiometrics = prefs.getBool('velvet_biometrics_enabled');
      if (cachedBiometrics != null && cachedBiometrics != _biometricsEnabled) {
        setState(() => _biometricsEnabled = cachedBiometrics);
      }
      final secureLocked = _isSettingsLocked ||
          await ref.read(secureStorageProvider).isSettingsBiometricsEnabled();
      if (!mounted) return;
      if (secureLocked && !_settingsUnlockedThisVisit) {
        setState(() => _isSettingsLocked = true);
        final ok = await _authenticateSettingsAccess();
        if (!mounted || !ok) return;
      }
      _runPostUnlockActions();
    });
    _loadSettings();
  }

  void _runPostUnlockActions() {
    if (!mounted) return;
    TabTour.showIfNeeded(AppTab.settings, context);
    if (widget.initialSection == 'github') {
      _showAccountsIntegrationsSheet(context, ref);
    } else if (widget.initialSection == 'security') {
      _showSecurityPrivacySheet(context, ref);
    }
  }

  Future<bool> _authenticateSettingsAccess() async {
    if (_settingsAuthInFlight) return false;
    _settingsAuthInFlight = true;
    try {
      final auth = LocalAuthentication();
      final canBio = await auth.canCheckBiometrics;
      final supported = canBio || await auth.isDeviceSupported();
      if (!supported) {
        if (mounted) {
          setState(() {
            _isSettingsLocked = false;
            _settingsUnlockedThisVisit = true;
          });
        }
        return true;
      }
      final didAuth = await auth.authenticate(
        localizedReason: 'Verify identity to open Settings',
        options: const AuthenticationOptions(
          biometricOnly: false,
          stickyAuth: true,
          useErrorDialogs: true,
        ),
      );
      if (didAuth && mounted) {
        setState(() {
          _isSettingsLocked = false;
          _settingsUnlockedThisVisit = true;
        });
        return true;
      }
      return false;
    } catch (_) {
      return false;
    } finally {
      _settingsAuthInFlight = false;
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  int _dailyNotifFrequency = 3;

  Future<void> _loadSettings() async {
    try {
      final secureStorage = ref.read(secureStorageProvider);
      final backupService = ref.read(googleBackupServiceProvider);
      final prefs = ref.read(sharedPreferencesProvider);

      final results = await Future.wait([
        secureStorage.isBiometricsEnabled(),           // 0
        secureStorage.isNotifyIdeaVaultEnabled(),       // 1
        secureStorage.isNotifyProjectStaleEnabled(),    // 2
        secureStorage.isNotifyResearchPaperEnabled(),   // 3
        secureStorage.isNotifyJobApplicationEnabled(),  // 4
        backupService.isUserSignedIn(),                 // 5
        backupService.getUserEmail(),                   // 6
        secureStorage.getNotificationStartHour(),       // 7
        secureStorage.getNotificationEndHour(),         // 8
        secureStorage.getNotificationDailyFrequency(),  // 9
        secureStorage.getNotificationExactHour(),       // 10
        secureStorage.getNotificationExactMinute(),     // 11
        secureStorage.isSettingsBiometricsEnabled(),    // 12
      ]);

      if (mounted) {
        setState(() {
          _biometricsEnabled = results[0] as bool;
          _notifyIdea = results[1] as bool;
          _notifyProject = results[2] as bool;
          _notifyPaper = results[3] as bool;
          _notifyJob = results[4] as bool;
          _isGoogleSignedIn = results[5] as bool;
          _googleUserEmail = results[6] as String?;
          _startHour = results[7] as int;
          _endHour = results[8] as int;
          final savedFreq = prefs.getInt('pariyojana_notif_daily_frequency');
          _dailyNotifFrequency = savedFreq != null ? savedFreq.clamp(1, 4) : ((results[9] as int).clamp(1, 4));
          _exactReminderHour = results[10] as int;
          _exactReminderMinute = results[11] as int;
          _settingsBiometricsEnabled = results[12] as bool;
          _masterNotifications = prefs.getBool('notifications_master_enabled') ?? true;
          _notificationSounds = prefs.getBool('notification_sounds_enabled') ?? true;
          _dailyProgressNotif = prefs.getBool('daily_progress_notification_enabled') ?? true;
          _streakEmergencyEnabled = prefs.getBool('streak_emergency_enabled') ?? true;
          _isLoading = false;
        });

        _lockscreenPrivacyMode = await LockscreenPrivacyService.isEnabled();
        if (mounted) setState(() {});

        // Sync dynamic shortcuts on launch
        final streakDays = prefs.getInt('streak_current_days') ?? 0;
        unawaited(SystemIntegrationService.syncDynamicShortcuts(streakDays: streakDays));

        // Sync to SharedPreferences for zero-lag subsequent loads
        unawaited(prefs.setBool('velvet_biometrics_enabled', _biometricsEnabled));
        _hapticsEnabled = prefs.getBool('haptics_enabled') ?? true;
        unawaited(prefs.setBool('velvet_notify_idea_vault', _notifyIdea));
        unawaited(prefs.setBool('velvet_notify_project_stale', _notifyProject));
        unawaited(prefs.setBool('velvet_notify_research_paper', _notifyPaper));
        unawaited(prefs.setBool('velvet_notify_job_application', _notifyJob));
        unawaited(prefs.setInt('pariyojana_notif_daily_frequency', _dailyNotifFrequency));
        unawaited(prefs.setInt('pariyojana_notif_exact_hour', _exactReminderHour));
        unawaited(prefs.setInt('pariyojana_notif_exact_minute', _exactReminderMinute));
        unawaited(prefs.setBool('velvet_google_signed_in', _isGoogleSignedIn));
        if (_googleUserEmail != null) {
          unawaited(prefs.setString('velvet_google_user_email', _googleUserEmail!));
        }
        unawaited(prefs.setInt('pariyojana_notif_start_hour', _startHour));
        unawaited(prefs.setInt('pariyojana_notif_end_hour', _endHour));
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _showIntroGuideSheet() {
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const AppIntroductionSheet(),
    );
  }

  void _showTechnicalSecurityModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        return Container(
          height: MediaQuery.of(ctx).size.height * 0.78,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: isDark ? VelvetColors.darkSurface : VelvetColors.cream,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(width: 36, height: 4, decoration: BoxDecoration(color: VelvetColors.border(ctx), borderRadius: BorderRadius.circular(2))),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  const Icon(Icons.shield_rounded, color: VelvetColors.coralPeach, size: 24),
                  const SizedBox(width: 10),
                  Text(
                    'Privacy & Device Security',
                    style: TextStyle(fontFamily: GoogleFonts.ubuntu().fontFamily, fontSize: 18, fontWeight: FontWeight.bold, color: VelvetColors.textPrimary(ctx)),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text('Your data is encrypted locally on your phone. Only you hold the keys.', style: TextStyle(fontSize: 12, color: VelvetColors.textSecondary(ctx))),
              const SizedBox(height: 18),
              Expanded(
                child: ListView(
                  children: [
                    _buildSecSpecItem(ctx, 'On-Device 256-bit AES Encryption', 'All your ideas, projects, papers, and jobs are encrypted safely on your device.'),
                    _buildSecSpecItem(ctx, 'Hardware Key Protection', 'Your encryption keys are stored safely inside your phone\'s dedicated security chip.'),
                    _buildSecSpecItem(ctx, 'Screen Privacy & Anti-Snooping', 'Blocks unauthorized screen recordings and screenshots, and clears sensitive memory automatically.'),
                    _buildSecSpecItem(ctx, 'Encrypted Cloud Backups', 'Google Drive backups are encrypted with a unique key on your phone before uploading to your private cloud storage.'),
                    _buildSecSpecItem(ctx, 'Zero Ads & Zero Tracking', 'No ads, no analytics tracking, and no background data collection. Your data stays 100% yours.'),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSecSpecItem(BuildContext ctx, String title, String desc) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: ClayCard(
        color: VelvetColors.surface(ctx),
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: VelvetColors.textPrimary(ctx))),
            const SizedBox(height: 4),
            Text(desc, style: TextStyle(fontSize: 11.5, color: VelvetColors.textSecondary(ctx), height: 1.45)),
          ],
        ),
      ),
    );
  }

  Widget _buildSettingsLockGate(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Container(
          padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
            color: VelvetColors.cardSurface(context),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: isDark ? Colors.white12 : const Color(0xFFE4E4E7),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: VelvetColors.coralPeach.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.fingerprint_rounded,
                  size: 32,
                  color: VelvetColors.coralPeach,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Settings Locked',
                style: TextStyle(
                  fontFamily: GoogleFonts.ubuntu().fontFamily,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: VelvetColors.textPrimary(context),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Verify with your fingerprint or device PIN to access workspace controls.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.45,
                  color: VelvetColors.textSecondary(context),
                ),
              ),
              const SizedBox(height: 22),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () async {
                    final ok = await _authenticateSettingsAccess();
                    if (ok && mounted) _runPostUnlockActions();
                  },
                  icon: const Icon(Icons.lock_open_rounded, size: 18),
                  label: const Text('Unlock Settings'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: VelvetColors.coralPeach,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => context.pop(),
                child: Text(
                  'Go Back',
                  style: TextStyle(
                    color: VelvetColors.textSecondary(context),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRedesignedSearchBar(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Clean minimal search field
        Container(
          height: 44,
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF141417) : Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: _searchQuery.isNotEmpty
                  ? VelvetColors.coralPeach
                  : (isDark ? Colors.white12 : const Color(0xFFE4E4E7)),
              width: _searchQuery.isNotEmpty ? 1.4 : 1.0,
            ),
          ),
          child: Row(
            children: [
              const SizedBox(width: 14),
              const Icon(Icons.search_rounded, color: VelvetColors.coralPeach, size: 21),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _searchCtrl,
                  style: TextStyle(
                    fontSize: 13.5,
                    color: VelvetColors.textPrimary(context),
                  ),
                  decoration: InputDecoration(
                    hintText: 'Search settings, models, security...',
                    hintStyle: TextStyle(
                      fontSize: 12.5,
                      color: VelvetColors.textSecondary(context),
                    ),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                  onChanged: (val) {
                    setState(() => _searchQuery = val.trim());
                  },
                ),
              ),
              if (_searchQuery.isNotEmpty)
                IconButton(
                  icon: const Icon(Icons.close_rounded, size: 18),
                  color: VelvetColors.textSecondary(context),
                  onPressed: () {
                    _searchCtrl.clear();
                    setState(() => _searchQuery = '');
                  },
                )
              else
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      'Search',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: VelvetColors.textSecondary(context),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),

        const SizedBox(height: 10),

        // Quick Category Filter Chips
        SizedBox(
          height: 36,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: _categories.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, idx) {
              final cat = _categories[idx];
              final isSelected = _selectedCategory == cat;

              return GestureDetector(
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _selectedCategory = cat);
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? VelvetColors.coralPeach
                        : (isDark ? const Color(0xFF21262D) : const Color(0xFFF0EBE4)),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isSelected
                          ? VelvetColors.coralPeach
                          : (isDark ? Colors.white10 : Colors.black12),
                    ),
                    boxShadow: isSelected
                        ? [
                            BoxShadow(
                              color: VelvetColors.coralPeach.withValues(alpha: 0.3),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ]
                        : null,
                  ),
                  child: Text(
                    cat,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                      color: isSelected
                          ? Colors.white
                          : VelvetColors.textPrimary(context),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: isDark ? VelvetColors.darkBg : const Color(0xFFFDF6F0),
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, color: VelvetColors.iconColor(context)),
          onPressed: () => context.pop(),
        ),
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: ColoredBox(
              color: isDark ? const Color(0xFF000000) : const Color(0xFFF7F6F3),
            ),
          ),
          SafeArea(
            bottom: false,
            child: _isSettingsLocked
                ? _buildSettingsLockGate(context)
                : _isLoading
                    ? const Center(
                        child: CircularProgressIndicator(color: VelvetColors.coralPeach),
                      )
                    : CustomScrollView(
                    physics: const AlwaysScrollableScrollPhysics(
                      parent: BouncingScrollPhysics(),
                    ),
                    // ─── PERFORMANCE: Each section is its own SliverToBoxAdapter.
                    // Flutter's sliver protocol skips off-screen adapters entirely
                    // during layout, eliminating the ~40fps drop caused by a single
                    // SliverChildListDelegate.fixed([]) that materialised the entire
                    // ~7k-line widget tree on every build. Sections hidden by
                    // _sectionMatches() collapse to SizedBox.shrink() — they remain
                    // in the sliver list for correct scroll-extent accounting but
                    // impose zero render cost.
                    slivers: [
                      // ── Spacer + Header + Search bar ─────────────────────────
                      SliverPadding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        sliver: SliverToBoxAdapter(
                          child: RepaintBoundary(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const SizedBox(height: 12),
                                Text(
                                  'Settings',
                                  style: TextStyle(
                                    fontFamily: GoogleFonts.ubuntu().fontFamily,
                                    fontSize: 26,
                                    fontWeight: FontWeight.w900,
                                    color: VelvetColors.textPrimary(context),
                                    letterSpacing: -0.3,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Personalize, secure & configure your workspace.',
                                  style: TextStyle(
                                    color: VelvetColors.textSecondary(context),
                                    fontSize: 12.5,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                _buildRedesignedSearchBar(context),
                                const SizedBox(height: 20),
                              ],
                            ),
                          ),
                        ),
                      ),

                      // ── 1. Executive Profile ────────────────────────────────
                      SliverPadding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        sliver: SliverToBoxAdapter(
                          child: _sectionMatches('account', ['profile', 'name', 'identity', 'email', 'avatar', 'user', 'executive'])
                              ? const RepaintBoundary(
                                  child: Padding(
                                    padding: EdgeInsets.only(bottom: 24),
                                    child: _EditableUserProfileCard(),
                                  ),
                                )
                              : const SizedBox.shrink(),
                        ),
                      ),

                      // ── 1b. Blinky Supporter (pinned below profile) ─────────
                      SliverPadding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        sliver: SliverToBoxAdapter(
                          child: _sectionMatches('account', ['profile', 'blinky', 'name', 'identity', 'user'])
                              ? const RepaintBoundary(
                                  child: Padding(
                                    padding: EdgeInsets.only(bottom: 16),
                                    child: _BlinkySupporterCard(),
                                  ),
                                )
                              : const SizedBox.shrink(),
                        ),
                      ),

                      // ── 2. Vadya Music (inline deck) ────────────────────────
                      SliverPadding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        sliver: SliverToBoxAdapter(
                          child: _sectionMatches('music', ['music', 'sound', 'vadya', 'soundtrack', 'audio', 'player', 'song'])
                              ? RepaintBoundary(
                                  child: Padding(
                                    padding: const EdgeInsets.only(bottom: 24),
                                    child: _buildVadyaMusicSection(context),
                                  ),
                                )
                              : const SizedBox.shrink(),
                        ),
                      ),

                      // ── 4. App Controls — unified 5-section card ─────────────
                      SliverPadding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        sliver: SliverToBoxAdapter(
                          child: _sectionMatches('controls', [
                            // accounts
                            'google', 'cloud', 'sync', 'ai', 'key', 'byok', 'github', 'repo', 'account', 'integrations', 'backup',
                            // appearance
                            'appearance', 'theme', 'accent', 'dark', 'light', 'font', 'typography', 'logo', 'widget', 'toggle', 'glyph',
                            // security
                            'security', 'privacy', 'biometric', 'fingerprint', 'pin', 'lock', 'shield', 'encryption', 'sqlcipher', 'forensic', 'battery',
                            // notifications
                            'notifications', 'notification', 'reminder', 'reminders', 'schedule', 'quiet hours', 'daily', 'alerts',
                            // culture
                            'culture', 'language', 'gita', 'shloka', 'hindi', 'kannada', 'english', 'marathi',
                          ])
                              ? RepaintBoundary(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      _buildSettingsSectionLabel(context, 'App controls'),
                                      const SizedBox(height: 10),
                                      _buildAppControlsCard(context, ref),
                                      const SizedBox(height: 24),
                                    ],
                                  ),
                                )
                              : const SizedBox.shrink(),
                        ),
                      ),

                      // ── 5. Guides & Help ──────────────────────────────────────
                      SliverPadding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        sliver: SliverToBoxAdapter(
                          child: _sectionMatches('guides', ['guide', 'help', 'tour', 'welcome', 'what\'s new', 'compass', 'pillars', 'blinky'])
                              ? RepaintBoundary(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      _buildSettingsSectionLabel(context, 'Guides & help'),
                                      const SizedBox(height: 10),
                                      _buildStreamlinedGuidesSection(context),
                                      const SizedBox(height: 24),
                                    ],
                                  ),
                                )
                              : const SizedBox.shrink(),
                        ),
                      ),

                      // ── 5b. Inspired Minds Orbit (after Replay Tab Tours) ────
                      SliverPadding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        sliver: SliverToBoxAdapter(
                          child: _sectionMatches('orbit', ['orbit', 'inspired', 'inspiration', 'peer', 'network', 'minds', 'cosmos', 'people'])
                              ? RepaintBoundary(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      _buildSettingsSectionLabel(context, 'Inspired minds'),
                                      const SizedBox(height: 10),
                                      _buildInspiredOrbitShowcaseCard(context),
                                      const SizedBox(height: 24),
                                    ],
                                  ),
                                )
                              : const SizedBox.shrink(),
                        ),
                      ),

                      // ── 6. About & Updates ────────────────────────────────
                      SliverPadding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        sliver: SliverToBoxAdapter(
                          child: _sectionMatches('developer', ['developer', 'about', 'creator', 'version', 'fps', 'hz', 'display', 'refresh', 'blinky', 'logout', 'core', 'feedback', 'bug', 'report', 'contact', 'issue', 'email', 'form'])
                              ? RepaintBoundary(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const RepaintBoundary(child: _DeveloperInfoCard()),
                                      const SizedBox(height: 16),
                                      _buildSampleDataCard(context),
                                      const SizedBox(height: 16),
                                      _buildVaultLogoutCard(context),
                                      const SizedBox(height: 16),
                                      _buildFeedbackAndDiagnosticsCard(context),
                                      const SizedBox(height: 96),
                                    ],
                                  ),
                                )
                              : const SizedBox.shrink(),
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────────────────────
  // Helper Section Builders
  // ─────────────────────────────────────────────────────────────────────────────



  Widget _buildGoogleCloudSyncCard(BuildContext context) {
    return ClayCard(
      color: VelvetColors.cardSurface(context),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.cloud_upload_outlined,
                  color: VelvetColors.iconColor(context), size: 24),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Google Cloud Sync & Encrypted Drive Backup',
                      style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: VelvetColors.textPrimary(context)),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _isGoogleSignedIn
                          ? 'Linked to $_googleUserEmail'
                          : 'Backup database to Google Drive AppData folder',
                      style: TextStyle(
                          fontSize: 12,
                          color: VelvetColors.textSecondary(context)),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            children: [
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: VelvetColors.surface(context),
                  foregroundColor: VelvetColors.textPrimary(context),
                  elevation: 1,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(color: VelvetColors.border(context)),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                ),
                onPressed: _googleSyncLoading
                    ? null
                    : () async {
                        setState(() => _googleSyncLoading = true);
                        final backupService = ref.read(googleBackupServiceProvider);
                        try {
                          if (_isGoogleSignedIn) {
                            final confirm = await showDialog<bool>(
                              context: context,
                              builder: (context) => AlertDialog(
                                backgroundColor: VelvetColors.surface(context),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                                title: Text('Sign Out?', style: TextStyle(color: VelvetColors.textPrimary(context), fontWeight: FontWeight.bold)),
                                content: Text('Disconnect from Google Drive backups? Local database changes will not sync.', style: TextStyle(color: VelvetColors.textPrimary(context))),
                                actions: [
                                  OutlinedButton(
                                    style: OutlinedButton.styleFrom(foregroundColor: VelvetColors.textPrimary(context)),
                                    onPressed: () => Navigator.of(context).pop(false),
                                    child: const Text('Cancel'),
                                  ),
                                  ElevatedButton(
                                    style: ElevatedButton.styleFrom(backgroundColor: VelvetColors.coralPeach, foregroundColor: Colors.white),
                                    onPressed: () => Navigator.of(context).pop(true),
                                    child: const Text('Yes, Sign Out'),
                                  ),
                                ],
                              ),
                            );
                            if (confirm != true) return;

                            await backupService.signOut();
                            setState(() {
                              _isGoogleSignedIn = false;
                              _googleUserEmail = null;
                            });
                            if (context.mounted) {
                              GlassSnackBar.show(context, 'Signed out of Google account.');
                            }
                          } else {
                            try {
                              final success = await backupService.signIn();
                              if (success) {
                                final email = await backupService.getUserEmail();
                                setState(() {
                                  _isGoogleSignedIn = true;
                                  _googleUserEmail = email;
                                });
                                if (context.mounted) {
                                  GlassSnackBar.show(context, 'Successfully signed in with Google!');
                                }
                              } else {
                                // On devices without GMS or if sign-in wasn't completed,
                                // immediately show the email link dialog so the button always responds.
                                if (context.mounted) {
                                  _showSettingsFallbackEmailDialog(context, backupService);
                                }
                              }
                            } catch (signInError) {
                              if (context.mounted) {
                                _showSettingsFallbackEmailDialog(context, backupService);
                              }
                            }
                          }
                        } catch (e) {
                          if (context.mounted) {
                            _showSettingsFallbackEmailDialog(context, backupService);
                          }
                        } finally {
                          if (mounted) {
                            setState(() => _googleSyncLoading = false);
                          }
                        }
                      },
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_googleSyncLoading) ...[
                      const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2, color: VelvetColors.coralPeach),
                      ),
                      const SizedBox(width: 8),
                    ] else if (!_isGoogleSignedIn) ...[
                      const Icon(Icons.account_circle_outlined, color: VelvetColors.coralPeach, size: 18),
                      const SizedBox(width: 8),
                    ],
                    Text(
                      _isGoogleSignedIn ? 'Sign Out' : 'Sign In with Google',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: VelvetColors.textPrimary(context)),
                    ),
                  ],
                ),
              ),
              if (_isGoogleSignedIn) ...[
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: VelvetColors.periwinkle,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  ),
                  icon: _googleSyncLoading
                      ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.sync, size: 16),
                  label: const Text('Sync Now'),
                  onPressed: _googleSyncLoading
                      ? null
                      : () async {
                          setState(() => _googleSyncLoading = true);
                          final backupService = ref.read(googleBackupServiceProvider);
                          try {
                            final db = ref.read(databaseProvider);
                            final success = await backupService.backupDatabaseToDrive(db: db);
                            if (success) {
                              if (context.mounted) {
                                GlassSnackBar.show(context, 'Database backup synced successfully!');
                              }
                            } else {
                              if (context.mounted) {
                                GlassSnackBar.show(context, 'Cloud sync failed. Check settings.');
                              }
                            }
                          } catch (e) {
                            if (context.mounted) {
                              GlassSnackBar.show(context, 'Sync failed: $e');
                            }
                          } finally {
                            setState(() => _googleSyncLoading = false);
                          }
                        },
                ),
                const SizedBox(width: 8),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: VelvetColors.surface(context),
                    foregroundColor: VelvetColors.periwinkle,
                    elevation: 1,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: const BorderSide(color: VelvetColors.periwinkle),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  ),
                  icon: _googleSyncLoading
                      ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: VelvetColors.periwinkle))
                      : const Icon(Icons.cloud_download_outlined, size: 16),
                  label: const Text('Restore from Drive'),
                  onPressed: _googleSyncLoading ? null : () => _handleAutoRestoreFromDrive(context),
                ),
              ] else ...[
                Text(
                  'Sign in with Google first to enable sync →',
                  style: TextStyle(fontSize: 11, color: VelvetColors.textSecondary(context), fontStyle: FontStyle.italic),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _handleAutoRestoreFromDrive(BuildContext context) async {
    setState(() => _googleSyncLoading = true);
    try {
      final backupService = ref.read(googleBackupServiceProvider);
      String? hexKey = ref.read(decryptedDbKeyProvider);
      if (hexKey == null || hexKey.isEmpty) {
        hexKey = await ref.read(secureStorageProvider).getDatabaseKey();
      }

      final cleanKey = hexKey?.trim();
      if (cleanKey == null || !RegExp(r'^[0-9a-fA-F]{64}$').hasMatch(cleanKey)) {
        if (context.mounted) {
          GlassSnackBar.show(context, 'Unlock your vault with a valid security key to enable database restore.');
        }
        return;
      }

      final driveBackups = await backupService.listDriveBackups();
      if (driveBackups.isEmpty) {
        if (context.mounted) {
          GlassSnackBar.show(context, 'No encrypted database backups found in Google Drive AppData folder.');
        }
        return;
      }

      final latest = driveBackups.first;
      final rawBackupName = latest['name'] ?? 'Google Drive Backup';
      final backupName = SecuritySanitizer.sanitizeInput(rawBackupName.toString());
      final backupTime = latest['createdTime'] != null
          ? DateFormat('MMM d, yyyy h:mm a').format(DateTime.tryParse(latest['createdTime'] as String) ?? DateTime.now())
          : 'Recent';

      if (!context.mounted) return;

      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: VelvetColors.cardSurface(context),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Row(
            children: [
              const Icon(Icons.cloud_download_rounded, color: VelvetColors.periwinkle, size: 24),
              const SizedBox(width: 10),
              Text(
                'Auto-Restore from Cloud',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: VelvetColors.textPrimary(context)),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Found latest encrypted cloud backup:',
                style: TextStyle(fontSize: 13, color: VelvetColors.textSecondary(context)),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: VelvetColors.surface(context),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: VelvetColors.border(context)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      backupName.toString(),
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: VelvetColors.textPrimary(context)),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Created: $backupTime',
                      style: TextStyle(fontSize: 11, color: VelvetColors.textSecondary(context)),
                    ),
                    const SizedBox(height: 4),
                    const Row(
                      children: [
                        Icon(Icons.verified_rounded, color: VelvetColors.mint, size: 14),
                        SizedBox(width: 4),
                        Text(
                          'Protected with on-device encryption',
                          style: TextStyle(fontSize: 11, color: VelvetColors.mint, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'No file selection needed. The app will automatically download, verify, and reload your workspace.',
                style: TextStyle(fontSize: 12, color: VelvetColors.textPrimary(context)),
              ),
            ],
          ),
          actions: [
            OutlinedButton(
              style: OutlinedButton.styleFrom(foregroundColor: VelvetColors.textPrimary(context)),
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: VelvetColors.periwinkle, foregroundColor: Colors.white),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Restore Cloud Backup'),
            ),
          ],
        ),
      );

      if (confirm != true) return;

      final success = await backupService.restoreDatabaseFromDrive(
        hexKey: cleanKey,
        currentDb: ref.read(databaseProvider),
      );

      if (success) {
        _refreshWorkspaceAfterRestore();
        if (context.mounted) {
          GlassSnackBar.show(context, 'Workspace successfully restored from Google Drive!');
        }
      } else {
        if (context.mounted) {
          GlassSnackBar.show(context, 'Failed to restore database from Google Drive.');
        }
      }
    } catch (e) {
      if (context.mounted) {
        GlassSnackBar.show(context, 'Cloud restore error: $e');
      }
    } finally {
      if (mounted) setState(() => _googleSyncLoading = false);
    }
  }

  Widget _buildLocalDatabaseBackupCard(BuildContext context) {
    return ClayCard(
      color: VelvetColors.cardSurface(context),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.inventory_2_outlined,
                  color: VelvetColors.mint, size: 24),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Local Encrypted Database Backup & Auto-Import',
                      style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: VelvetColors.textPrimary(context)),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Automated cryptographic search & zero-touch restore',
                      style: TextStyle(
                          fontSize: 12,
                          color: VelvetColors.textSecondary(context)),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            'The app auto-detects, cryptographically verifies, and imports your latest backup snapshot with no file browsing required.',
            style: TextStyle(fontSize: 12, color: VelvetColors.textSecondary(context)),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: VelvetColors.surface(context),
                  foregroundColor: VelvetColors.textPrimary(context),
                  elevation: 1,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(color: VelvetColors.border(context)),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                ),
                icon: _localBackupLoading
                    ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: VelvetColors.mint))
                    : const Icon(Icons.save_alt_rounded, size: 16, color: VelvetColors.mint),
                label: const Text('Create Local Backup'),
                onPressed: (_localBackupLoading || _isAutoRestoring)
                    ? null
                    : () => _handleCreateLocalBackup(context),
              ),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: VelvetColors.mint,
                  foregroundColor: Colors.black,
                  elevation: 2,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                ),
                icon: _isAutoRestoring
                    ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black))
                    : const Icon(Icons.auto_fix_high_rounded, size: 16),
                label: const Text('Auto-Find & Restore Backup'),
                onPressed: (_localBackupLoading || _isAutoRestoring)
                    ? null
                    : () => _handleAutoFindAndRestoreLocal(context),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _handleCreateLocalBackup(BuildContext context) async {
    setState(() => _localBackupLoading = true);
    try {
      final db = ref.read(databaseProvider);
      final backup = await DatabaseRestoreService.createManualLocalBackup(db: db);
      if (backup != null) {
        final filename = backup.uri.pathSegments.last;
        if (context.mounted) {
          GlassSnackBar.show(context, 'Local encrypted snapshot saved: $filename');
        }
      } else {
        if (context.mounted) {
          GlassSnackBar.show(context, 'Could not create local backup');
        }
      }
    } catch (e) {
      if (context.mounted) {
        GlassSnackBar.show(context, 'Backup error: $e');
      }
    } finally {
      if (mounted) setState(() => _localBackupLoading = false);
    }
  }

  Future<void> _handleAutoFindAndRestoreLocal(BuildContext context) async {
    setState(() => _isAutoRestoring = true);
    try {
      String? hexKey = ref.read(decryptedDbKeyProvider);
      if (hexKey == null || hexKey.isEmpty) {
        hexKey = await ref.read(secureStorageProvider).getDatabaseKey();
      }

      if (hexKey == null || hexKey.isEmpty) {
        if (context.mounted) {
          GlassSnackBar.show(context, 'Unlock your vault to enable database restore.');
        }
        return;
      }

      // Auto-scan for authentic backups matching this key
      final candidate = await DatabaseRestoreService.findLatestVerifiedLocalBackup(hexKey);
      if (candidate == null) {
        if (context.mounted) {
          GlassSnackBar.show(context, 'No authentic encrypted backups matching your key were found on this device.');
        }
        return;
      }

      if (!context.mounted) return;

      final formattedDate = DateFormat('MMM d, yyyy h:mm a').format(candidate.modifiedTime);

      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: VelvetColors.cardSurface(context),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Row(
            children: [
              const Icon(Icons.verified_user_rounded, color: VelvetColors.mint, size: 24),
              const SizedBox(width: 10),
              Text(
                'Authentic Backup Found',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: VelvetColors.textPrimary(context)),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'The app automatically verified an authentic encrypted backup for your account:',
                style: TextStyle(fontSize: 13, color: VelvetColors.textSecondary(context)),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: VelvetColors.surface(context),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: VelvetColors.border(context)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      candidate.displayName,
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: VelvetColors.textPrimary(context)),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Source: ${candidate.source}',
                      style: TextStyle(fontSize: 11, color: VelvetColors.textSecondary(context)),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Saved: $formattedDate · ${candidate.formattedSize}',
                      style: TextStyle(fontSize: 11, color: VelvetColors.textSecondary(context)),
                    ),
                    const SizedBox(height: 6),
                    const Row(
                      children: [
                        Icon(Icons.check_circle_rounded, color: VelvetColors.mint, size: 14),
                        SizedBox(width: 4),
                        Text(
                          'On-Device Encryption Active',
                          style: TextStyle(fontSize: 11, color: VelvetColors.mint, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Restore and reload your workspace now?',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: VelvetColors.textPrimary(context)),
              ),
            ],
          ),
          actions: [
            OutlinedButton(
              style: OutlinedButton.styleFrom(foregroundColor: VelvetColors.textPrimary(context)),
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: VelvetColors.mint, foregroundColor: Colors.black),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Restore & Reload'),
            ),
          ],
        ),
      );

      if (confirm != true) return;

      final success = await DatabaseRestoreService.restoreDatabase(
        backupFile: candidate.file,
        hexKey: hexKey,
        currentDb: ref.read(databaseProvider),
      );

      if (success) {
        _refreshWorkspaceAfterRestore();
        if (context.mounted) {
          GlassSnackBar.show(context, 'Workspace successfully restored from verified backup!');
        }
      } else {
        if (context.mounted) {
          GlassSnackBar.show(context, 'Failed to restore database.');
        }
      }
    } catch (e) {
      if (context.mounted) {
        GlassSnackBar.show(context, 'Restore error: $e');
      }
    } finally {
      if (mounted) setState(() => _isAutoRestoring = false);
    }
  }

  void _refreshWorkspaceAfterRestore() {
    ref.invalidate(databaseProvider);
    ref.invalidate(requiredDatabaseProvider);
    ref.invalidate(projectsStreamProvider);
    ref.invalidate(ideasStreamProvider);
    ref.invalidate(sovereignIdeasProvider);
    ref.invalidate(researchPapersStreamProvider);
    ref.invalidate(jobApplicationsStreamProvider);
  }

  Widget _buildThemeAccentCard(BuildContext context) {
    return Consumer(
      builder: (context, ref, _) {
        final activeAccent = ref.watch(themeAccentProvider);
        final accentColor = VelvetColors.getAccentColor(activeAccent);
        final currentThemeMode = ref.watch(appThemeModeProvider);

        return ClayCard(
          color: VelvetColors.surface(context),
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: accentColor.withValues(alpha: 0.18),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.palette_rounded, size: 20, color: accentColor),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Theme & Display Mode',
                          style: TextStyle(
                            fontFamily: GoogleFonts.ubuntu().fontFamily,
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: VelvetColors.textPrimary(context),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          currentThemeMode == ThemeMode.system
                              ?'Following Android System schedule (Auto Day/Night)'
                              : (currentThemeMode == ThemeMode.dark
                                  ?'True AMOLED Pitch Black Active'
                                  : 'Clean Velvet Light Mode Active'),
                          style: TextStyle(
                            fontFamily: GoogleFonts.ubuntu().fontFamily,
                            fontSize: 11,
                            color: VelvetColors.textSecondary(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // 3-Way Mode Segment: System | Light | Dark/AMOLED
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: VelvetColors.cardSurface(context),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: VelvetColors.border(context)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _buildThemeModeSegment(
                        context,
                        ref,
                        label: 'System',
                        mode: ThemeMode.system,
                        isSelected: currentThemeMode == ThemeMode.system,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: _buildThemeModeSegment(
                        context,
                        ref,
                        label: 'Light',
                        mode: ThemeMode.light,
                        isSelected: currentThemeMode == ThemeMode.light,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: _buildThemeModeSegment(
                        context,
                        ref,
                        label: 'AMOLED',
                        mode: ThemeMode.dark,
                        isSelected: currentThemeMode == ThemeMode.dark,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 14),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                alignment: WrapAlignment.start,
                children: [
                  _buildThemeChip(ref, ThemeAccent.velvetCocoa, 'Velvet Coral', VelvetColors.coralPeach, activeAccent == ThemeAccent.velvetCocoa),
                  _buildThemeChip(ref, ThemeAccent.sunsetOrange, 'Sunset Orange', const Color(0xFFFF6D00), activeAccent == ThemeAccent.sunsetOrange),
                  _buildThemeChip(ref, ThemeAccent.pureWhite, 'Pure White', const Color(0xFFF8FAFC), activeAccent == ThemeAccent.pureWhite),
                  _buildThemeChip(ref, ThemeAccent.warmLatte, 'Warm Latte', const Color(0xFFD7CCC8), activeAccent == ThemeAccent.warmLatte),
                  _buildThemeChip(ref, ThemeAccent.cyberObsidian, 'Cyber Cyan', const Color(0xFF00E5FF), activeAccent == ThemeAccent.cyberObsidian),
                  _buildThemeChip(ref, ThemeAccent.vedicGold, 'Vedic Gold', const Color(0xFFD4AF37), activeAccent == ThemeAccent.vedicGold),
                  _buildThemeChip(ref, ThemeAccent.emeraldMint, 'Emerald Mint', const Color(0xFF10B981), activeAccent == ThemeAccent.emeraldMint),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildThemeModeSegment(
    BuildContext context,
    WidgetRef ref, {
    required String label,
    required ThemeMode mode,
    required bool isSelected,
  }) {
    return GestureDetector(
      onTap: () {
        ref.read(hapticServiceProvider).selectionClick();
        ref.read(appThemeModeProvider.notifier).setMode(mode);
        if (mode == ThemeMode.dark) {
          ref.read(themeAccentProvider.notifier).setAccent(ThemeAccent.cyberObsidian);
        } else if (mode == ThemeMode.light) {
          ref.read(themeAccentProvider.notifier).setAccent(ThemeAccent.velvetCocoa);
        }
        GlassSnackBar.show(
          context,
          mode == ThemeMode.system
              ?'System Default: Auto Light/Dark matching Android schedule'
              : (mode == ThemeMode.dark ?'True AMOLED Pitch Black Mode' : 'Light Mode Activated'),
        );
      },
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? VelvetColors.periwinkle : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
            color: isSelected ? Colors.white : VelvetColors.textSecondary(context),
          ),
        ),
      ),
    );
  }


  Widget _buildTypographySelector(BuildContext context) {
    return Consumer(
      builder: (context, ref, _) {
        final currentFont = ref.watch(appFontProvider);
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final previewStyle = currentFont.getPreviewTextStyle(context);

        return Container(
          width: double.infinity,
          margin: const EdgeInsets.symmetric(vertical: 4),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF0C0C0E) : const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: VelvetColors.periwinkle.withValues(alpha: isDark ? 0.35 : 0.25),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: VelvetColors.periwinkle.withValues(alpha: isDark ? 0.12 : 0.06),
                blurRadius: 14,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: VelvetColors.periwinkle.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.font_download_rounded, color: VelvetColors.periwinkle, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'App Font & Typography',
                          style: GoogleFonts.ubuntu(
                            fontWeight: FontWeight.bold,
                            fontSize: 14.5,
                            color: isDark ? Colors.white : const Color(0xFF0F172A),
                          ),
                        ),
                        Text(
                          'Active Typeface: ${currentFont.displayName}',
                          style: GoogleFonts.ubuntu(
                            fontSize: 11,
                            color: VelvetColors.periwinkle,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  GestureDetector(
                    onTap: () {
                      FocusManager.instance.primaryFocus?.unfocus();
                      ref.read(hapticServiceProvider).lightTap();
                      _showFontPickerSheet(context, ref);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: VelvetColors.periwinkle.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: VelvetColors.periwinkle.withValues(alpha: 0.3)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Font Studio',
                            style: GoogleFonts.ubuntu(
                              color: VelvetColors.periwinkle,
                              fontWeight: FontWeight.bold,
                              fontSize: 11,
                            ),
                          ),
                          const SizedBox(width: 3),
                          const Icon(Icons.arrow_forward_ios_rounded, size: 10, color: VelvetColors.periwinkle),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              InkWell(
                onTap: () {
                  FocusManager.instance.primaryFocus?.unfocus();
                  ref.read(hapticServiceProvider).lightTap();
                  _showFontPickerSheet(context, ref);
                },
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1E2433) : Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isDark ? Colors.white10 : const Color(0xFFE2E8F0),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            currentFont.displayName,
                            style: previewStyle.copyWith(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: isDark ? Colors.white : const Color(0xFF1E293B),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: VelvetColors.periwinkle.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              'LIVE SPECIMEN',
                              style: GoogleFonts.ubuntu(
                                fontSize: 8.5,
                                fontWeight: FontWeight.bold,
                                color: VelvetColors.periwinkle,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Aa Bb Gg 123 & ? !',
                        style: previewStyle.copyWith(
                          fontSize: 18,
                          color: VelvetColors.periwinkle,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Private Workspace • Built for Creators & Researchers',
                        style: previewStyle.copyWith(
                          fontSize: 12.5,
                          height: 1.4,
                          color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildAppLogoSelector(BuildContext context) {
    return _buildSettingItem(
      context,
      icon: Icons.auto_awesome_mosaic_rounded,
      title: 'Dynamic App Logo & Icon Switcher',
      subtitle: 'Personalize launcher icon aesthetic (Cocoa, Cyber, Gold, Sunset, White)',
      trailing: GestureDetector(
        onTap: () => _showAppLogoPicker(context, ref),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: VelvetColors.coralPeach.withValues(alpha: 0.2),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: VelvetColors.coralPeach),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(AppLogoHelper.getLogoIcon(ref.watch(appLogoProvider)), size: 14, color: VelvetColors.iconColor(context)),
              const SizedBox(width: 4),
              Text(
                AppLogoHelper.getLogoName(ref.watch(appLogoProvider)),
                style: TextStyle(color: VelvetColors.textPrimary(context), fontWeight: FontWeight.bold, fontSize: 11),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHomeScreenWidgetTile(BuildContext context) {
    return _buildSettingItem(
      context,
      icon: Icons.dashboard_customize_rounded,
      title: 'Android Home Screen Widget',
      subtitle: '1-Tap pin live counters & quick-capture widget to your launcher',
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: const Color(0xFF06B6D4).withValues(alpha: 0.2),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFF06B6D4)),
        ),
        child: const Text(
          'Pin Widget',
          style: TextStyle(color: Color(0xFF06B6D4), fontWeight: FontWeight.bold, fontSize: 11),
        ),
      ),
      onTap: () => _showHomeScreenWidgetGuide(context),
    );
  }

  Widget _buildQuickSettingsTileItem(BuildContext context) {
    return _buildSettingItem(
      context,
      icon: Icons.tune_rounded,
      title: 'Quick Settings Tile',
      subtitle: 'Add "Quick Capture" tile to Android notification panel for 1-tap capture',
      trailing: ElevatedButton.icon(
        onPressed: () async {
          final res = await SystemIntegrationService.requestAddQuickSettingsTile();
          if (context.mounted) {
            if (res == 'requested') {
              GlassSnackBar.show(context, 'Check system prompt above to confirm adding tile!');
            } else {
              unawaited(showDialog(
                context: context,
                builder: (ctx) => AlertDialog(
                  backgroundColor: VelvetColors.cardSurface(context),
                  title: const Text('Add Quick Settings Tile', style: TextStyle(fontWeight: FontWeight.bold)),
                  content: const Text(
                    '1. Swipe down from top of screen TWICE to open Quick Settings panel.\n'
                    '2. Tap the pencil / Edit icon.\n'
                    '3. Scroll down to find "Quick Capture" and drag it up into your active tiles.\n'
                    '4. Tap it anytime (even from lockscreen) to capture notes in 1 tap!',
                    style: TextStyle(height: 1.5),
                  ),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Got It')),
                  ],
                ),
              ));
            }
          }
        },
        icon: const Icon(Icons.add_rounded, size: 16),
        label: const Text('Add Tile', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
        style: ElevatedButton.styleFrom(
          backgroundColor: VelvetColors.coralPeach,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      ),
    );
  }

  Widget _buildDynamicShortcutsItem(BuildContext context) {
    return _buildSettingItem(
      context,
      icon: Icons.touch_app_rounded,
      title: 'Dynamic App Shortcuts',
      subtitle: 'Long-press Pariyojana app icon on home screen to launch Quick Capture, Streak & Projects',
      trailing: ElevatedButton.icon(
        onPressed: () async {
          final prefs = ref.read(sharedPreferencesProvider);
          final streakDays = prefs.getInt('streak_current_days') ?? 0;
          final ok = await SystemIntegrationService.syncDynamicShortcuts(streakDays: streakDays);
          if (context.mounted) {
            GlassSnackBar.show(
              context,
              ok ?'3 Shortcuts synced! Long-press Pariyojana icon on home screen.' : 'Shortcuts synced.',
            );
          }
        },
        icon: const Icon(Icons.sync_rounded, size: 16),
        label: const Text('Sync', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
        style: ElevatedButton.styleFrom(
          backgroundColor: VelvetColors.periwinkle,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      ),
    );
  }

  Widget _buildLockscreenPrivacyTile(BuildContext context, {StateSetter? onRefresh}) {
    return _buildSettingItem(
      context,
      icon: Icons.screen_lock_portrait_rounded,
      title: 'Lockscreen Privacy Mode',
      subtitle: 'Hide notification details on lockscreen until phone is unlocked',
      trailing: Switch(
        value: _lockscreenPrivacyMode,
        onChanged: (val) async {
          await LockscreenPrivacyService.setEnabled(val);
          setState(() => _lockscreenPrivacyMode = val);
          onRefresh?.call(() => _lockscreenPrivacyMode = val);
          if (context.mounted) {
            GlassSnackBar.show(
              context,
              val ?'Lockscreen Privacy Mode Active' : 'Lockscreen Privacy Disabled',
            );
          }
        },
        activeThumbColor: VelvetColors.mint,
        activeTrackColor: VelvetColors.mint.withValues(alpha: 0.5),
      ),
    );
  }

  Widget _buildSettingsSectionLabel(BuildContext context, String text) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: VelvetColors.textSecondary(context),
        ),
      ),
    );
  }

  Widget _buildInspiredOrbitShowcaseCard(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const accent = Color(0xFFA855F7);

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF111114) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark ? Colors.white10 : const Color(0xFFE4E4E7),
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Stack(
          children: [
            Positioned(
              right: 16,
              top: 16,
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: accent.withValues(alpha: isDark ? 0.16 : 0.11),
                ),
                child: const Center(
                  child: ProfessionalIcon('GLOBE', size: 20, color: accent),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFA855F7).withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: const Color(0xFFA855F7).withValues(alpha: 0.5),
                            width: 1,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.hub_rounded, size: 12, color: Color(0xFFA855F7)),
                            const SizedBox(width: 5),
                            Text(
                              'COSMIC PEER ORBIT',
                              style: GoogleFonts.ubuntu(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFFA855F7),
                                letterSpacing: 0.8,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Inspired Minds Orbit',
                    style: GoogleFonts.ubuntu(
                      fontSize: 19,
                      fontWeight: FontWeight.w900,
                      color: isDark ? Colors.white : const Color(0xFF1E1B4B),
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Explore concentric orbits of thinkers, mentors & peers. Tap to view real-time inspiration pulses and motivational quotes.',
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.4,
                      color: isDark ? const Color(0xFFCBD5E1) : const Color(0xFF475569),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      ElevatedButton.icon(
                        onPressed: () {
                          ref.read(hapticServiceProvider).mediumImpact();
                          InspirationOrbitSheet.show(context);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFA855F7),
                          foregroundColor: Colors.white,
                          elevation: 4,
                          shadowColor: const Color(0xFFA855F7).withValues(alpha: 0.5),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                        ),
                        icon: const Icon(Icons.rocket_launch_rounded, size: 16),
                        label: Text(
                          'Open Inspired Orbit',
                          style: GoogleFonts.ubuntu(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }


  void _showHomeScreenWidgetGuide(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pageCtrl = PageController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {

            return Container(
              constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.86),
              decoration: BoxDecoration(
                color: VelvetColors.surface(ctx),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
                border: Border.all(color: VelvetColors.border(ctx)),
              ),
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Drag handle
                  Container(
                    width: 40, height: 4,
                    decoration: BoxDecoration(color: VelvetColors.border(ctx), borderRadius: BorderRadius.circular(2)),
                  ),
                  const SizedBox(height: 16),

                  // Header
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xFF06B6D4).withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.dashboard_customize_rounded, color: Color(0xFF06B6D4), size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Android Home Screen Widgets',
                              style: GoogleFonts.ubuntu(fontSize: 15, fontWeight: FontWeight.bold, color: VelvetColors.textPrimary(ctx))),
                            Text('2 widget styles (2x2 & 4x1) — swipe to preview',
                              style: TextStyle(fontSize: 11, color: VelvetColors.textSecondary(ctx))),
                          ],
                        ),
                      ),
                      IconButton(icon: const Icon(Icons.close_rounded, size: 20), onPressed: () => Navigator.pop(ctx)),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // PageView widget showcase
                  SizedBox(
                    height: 215,
                    child: PageView(
                      controller: pageCtrl,
                      onPageChanged: (_) => setSheetState(() {}),
                      children: [
                        // ── Widget 1: 2x2 Quad Stats ──────────────────────────
                        WidgetPreviewCard(
                          isDark: isDark,
                          badge: '1/2 (2x2)',
                          badgeColor: VelvetColors.coralPeach,
                          title: '2x2 QUAD STATS WIDGET',
                          titleEmoji: 'APP',
                          description: '2x2 home screen grid: Ideas, Projects, Papers & Jobs live counters',
                          previewChild: Column(
                            children: [
                              Row(
                                children: [
                                  Expanded(child: MiniStatTile(isDark: isDark, label: 'Ideas', value: 'Real-Time', color: VelvetColors.coralPeach)),
                                  const SizedBox(width: 8),
                                  Expanded(child: MiniStatTile(isDark: isDark, label: 'Projects', value: 'Active', color: const Color(0xFF06B6D4))),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  Expanded(child: MiniStatTile(isDark: isDark, label: 'Papers', value: 'Library', color: VelvetColors.periwinkle)),
                                  const SizedBox(width: 8),
                                  Expanded(child: MiniStatTile(isDark: isDark, label: 'Jobs', value: 'Tracked', color: VelvetColors.mint)),
                                ],
                              ),
                            ],
                          ),
                        ),
                        // ── Widget 2: 4x1 Command Strip ─────────────────────────
                        WidgetPreviewCard(
                          isDark: isDark,
                          badge: '2/2 (4x1)',
                          badgeColor: const Color(0xFF06B6D4),
                          title: '4x1 COMMAND STRIP',
                          titleEmoji: 'FAST',
                          description: 'Horizontal quick access dock with 4 live status indicators',
                          previewChild: Row(
                            children: [
                              Expanded(child: MiniStatTile(isDark: isDark, label: 'Ideas', value: 'Ideas', color: VelvetColors.coralPeach)),
                              const SizedBox(width: 6),
                              Expanded(child: MiniStatTile(isDark: isDark, label: 'Proj', value: 'Proj', color: const Color(0xFF06B6D4))),
                              const SizedBox(width: 6),
                              Expanded(child: MiniStatTile(isDark: isDark, label: 'Res', value: 'Res', color: VelvetColors.periwinkle)),
                              const SizedBox(width: 6),
                              Expanded(child: MiniStatTile(isDark: isDark, label: 'Jobs', value: 'Jobs', color: VelvetColors.mint)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Page dot indicators
                  const SizedBox(height: 10),
                  StatefulBuilder(
                    builder: (_, setDotState) {
                      pageCtrl.addListener(() { if (pageCtrl.hasClients) setDotState(() {}); });
                      final page = pageCtrl.hasClients ? (pageCtrl.page ?? 0).round() : 0;
                      return Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(2, (i) {
                          return AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            margin: const EdgeInsets.symmetric(horizontal: 4),
                            width: i == page ? 20 : 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: i == page ? VelvetColors.coralPeach : VelvetColors.border(ctx),
                              borderRadius: BorderRadius.circular(4),
                            ),
                          );
                        }),
                      );
                    },
                  ),

                  const SizedBox(height: 16),

                  // 1-Tap Pin Button
                  StatefulBuilder(
                    builder: (btnCtx, _) {
                      final currentPage = pageCtrl.hasClients ? (pageCtrl.page ?? 0).round() : 0;
                      final isStrip = currentPage == 1;
                      return SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          icon: const Icon(Icons.push_pin_rounded, size: 18),
                          label: Text(
                            isStrip ?'Pin 4x1 Strip to Home Screen' : 'Pin 2x2 Widget to Home Screen',
                            style: GoogleFonts.ubuntu(fontWeight: FontWeight.bold, fontSize: 14),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: isStrip ? const Color(0xFF06B6D4) : VelvetColors.coralPeach,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                          ),
                          onPressed: () async {
                            Navigator.pop(ctx);
                            await ref.read(hapticServiceProvider).mediumImpact();
                            try {
                              final db = ref.read(databaseProvider);
                              if (db != null) {
                                await HomeWidgetService.syncWithDatabase(db);
                              }
                            } catch (_) {}
                            try {
                              if (isStrip) {
                                await HomeWidget.requestPinWidget(
                                  name: 'PariyojanaWidgetStrip',
                                  androidName: 'PariyojanaWidgetStrip',
                                  qualifiedAndroidName: 'com.navii.pariyojana.PariyojanaWidgetStrip',
                                );
                              } else {
                                await HomeWidget.requestPinWidget(
                                  name: 'PariyojanaWidget',
                                  androidName: 'PariyojanaWidget',
                                  qualifiedAndroidName: 'com.navii.pariyojana.PariyojanaWidget',
                                );
                              }
                            } catch (e) {
                              if (context.mounted) {
                                GlassSnackBar.show(context, 'Long press your home screen → Widgets → Pariyojana.');
                              }
                            }
                          },
                        ),
                      );
                    },
                  ),

                  const SizedBox(height: 10),

                  // Manual Placement Guide
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: VelvetColors.cardSurface(ctx),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: VelvetColors.border(ctx)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Manual Setup (all launchers supported):', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: VelvetColors.textPrimary(ctx))),
                        const SizedBox(height: 4),
                        Text('1. Touch & hold an empty space on your home screen.', style: TextStyle(fontSize: 10.5, color: VelvetColors.textSecondary(ctx))),
                        Text('2. Tap "Widgets" → scroll to "Pariyojana".', style: TextStyle(fontSize: 10.5, color: VelvetColors.textSecondary(ctx))),
                        Text('3. Long-press the widget type you want and drag it onto your screen.', style: TextStyle(fontSize: 10.5, color: VelvetColors.textSecondary(ctx))),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // ── Widget preview helper widgets ───────────────────────────────────────────

  Widget _buildVadyaMusicSection(BuildContext context) {
    return const _VadyaMusicPlayerDeck();
  }

  Widget _buildOptionalFeatureToggles(BuildContext context) {
    return Builder(
      builder: (context) {
        // CMD Centre Terminal and Mitnick AI Assistant are always-on features
        // accessible from the Dynamic Island — no toggle needed in Settings.
        return const SizedBox.shrink();
      },
    );
  }

  Widget _buildSecurityPill(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: VelvetColors.periwinkle.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: VelvetColors.periwinkle.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.speed_rounded, color: VelvetColors.periwinkle, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Smooth Performance: Encryption, search indexing, and AI tasks run smoothly in the background so the app stays fast and responsive.',
              style: TextStyle(fontSize: 10.5, color: VelvetColors.textPrimary(context).withValues(alpha: 0.8), height: 1.35),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBiometricUnlockTile(BuildContext context, {StateSetter? onRefresh}) {
    return _buildSettingItem(
      context,
      icon: Icons.fingerprint,
      title: 'Biometric Unlock',
      subtitle: 'Gate vault behind fingerprint or face unlock',
      trailing: Switch(
        value: _biometricsEnabled,
        onChanged: (val) async {
          // Update UI immediately so toggle animates without waiting for storage write
          setState(() => _biometricsEnabled = val);
          onRefresh?.call(() {});
          final secureStorage = ref.read(secureStorageProvider);
          await secureStorage.setBiometricsEnabled(val);
          // Keep SharedPrefs in sync for fast reads on next open
          final prefs = ref.read(sharedPreferencesProvider);
          unawaited(prefs.setBool('velvet_biometrics_enabled', val));
          if (context.mounted) {
            GlassSnackBar.show(context, val ?'Biometric Unlock Enabled' : 'Biometric Unlock Disabled');
          }
        },
        activeThumbColor: VelvetColors.coralPeach,
        activeTrackColor: VelvetColors.coralPeach.withValues(alpha: 0.5),
      ),
    );
  }

  Widget _buildBatteryExemptionTile(BuildContext context) {
    return _buildSettingItem(
      context,
      icon: Icons.battery_saver_rounded,
      title: 'Unrestricted Background Execution',
      subtitle: 'Allow Pariyojana AI agents to fetch & process data uninterrupted',
      trailing: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: VelvetColors.coralPeach,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        onPressed: () async {
          const MethodChannel channel = MethodChannel('com.navii.velvet/icon');
          try {
            await channel.invokeMethod('openBatterySettings');
            if (context.mounted) GlassSnackBar.show(context, 'Opened Android Battery Exemption Settings');
          } catch (_) {
            if (context.mounted) GlassSnackBar.show(context, 'Background execution active for Pariyojana');
          }
        },
        child: const Text('Grant', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
      ),
    );
  }

  // ── App Controls unified card ────────────────────────────────────────────────
  Widget _buildAppControlsCard(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Each entry: (icon, accent, emoji, title, subtitle, onTap)
    final items = <(IconData, Color, String, String, String, VoidCallback)>[
      (
        Icons.link_rounded,
        VelvetColors.periwinkle,
        'LINK',
        'Accounts & Integrations',
        'Google Sync · Database Backups · AI Keys · GitHub',
        () => _showAccountsIntegrationsSheet(context, ref),
      ),
      (
        Icons.palette_rounded,
        VelvetColors.coralPeach,
        'UI',
        'Appearance',
        'Theme · Typography · Widgets · Quick Settings & Shortcuts',
        () => _showAppearanceSoundSheet(context, ref),
      ),
      (
        Icons.shield_rounded,
        VelvetColors.mint,
        'SEC',
        'Security & Privacy',
        'Biometrics · Encryption · Lockscreen Privacy · Anti-Snoop',
        () => _showSecurityPrivacySheet(context, ref),
      ),
      (
        Icons.notifications_active_rounded,
        const Color(0xFF8B5CF6),
        '•',
        'Notifications & Alerts',
        'Quiet hours · Schedule · Daily Reminders · Streak Alerts',
        () => _showNotificationsControlSheet(context),
      ),
      (
        Icons.language_rounded,
        const Color(0xFFF59E0B),
        'WEB',
        'Culture & Language',
        'Gita · App Language · Region',
        () => _showCultureLanguageSheet(context, ref),
      ),
    ];

    final mainContainer = Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF111114) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark ? Colors.white10 : const Color(0xFFE4E4E7),
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Column(
          children: List.generate(items.length, (i) {
            final (icon, accent, emoji, title, subtitle, onTap) = items[i];
            final isLast = i == items.length - 1;
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: onTap,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                      child: Row(
                        children: [
                          // Clean soft-tinted icon badge
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: isDark ? 0.16 : 0.11),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Center(
                              child: Icon(icon, size: 19, color: accent),
                            ),
                          ),
                          const SizedBox(width: 14),
                          // Title + subtitle
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  title,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: -0.15,
                                    color: VelvetColors.textPrimary(context),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  subtitle,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: VelvetColors.textSecondary(context),
                                    height: 1.3,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 18,
                            color: VelvetColors.textSecondary(context).withValues(alpha: 0.65),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (!isLast)
                  Divider(
                    height: 1,
                    thickness: 1,
                    indent: 64,
                    endIndent: 14,
                    color: isDark ? Colors.white10 : const Color(0xFFF1F5F9),
                  ),
              ],
            );
          }),
        ),
      ),
    );

    if (_selectedCategory == 'AI & Models') {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          mainContainer,
          const SizedBox(height: 16),
          const RepaintBoundary(child: AiKeysByokCard()),
        ],
      );
    } else if (_selectedCategory == 'GitHub') {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          mainContainer,
          const SizedBox(height: 16),
          const RepaintBoundary(child: GitHubConnectionCard()),
        ],
      );
    } else if (_selectedCategory == 'Backup') {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          mainContainer,
          const SizedBox(height: 16),
          RepaintBoundary(child: _buildGoogleCloudSyncCard(context)),
          const SizedBox(height: 16),
          RepaintBoundary(child: _buildLocalDatabaseBackupCard(context)),
        ],
      );
    } else if (_selectedCategory == 'Appearance') {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          mainContainer,
          const SizedBox(height: 16),
          RepaintBoundary(child: _buildThemeAccentCard(context)),
          const SizedBox(height: 14),
          RepaintBoundary(child: _buildTypographySelector(context)),
          const SizedBox(height: 14),
          RepaintBoundary(child: _buildHomeScreenWidgetTile(context)),
          const SizedBox(height: 14),
          RepaintBoundary(child: _buildQuickSettingsTileItem(context)),
          const SizedBox(height: 14),
          RepaintBoundary(child: _buildDynamicShortcutsItem(context)),
          const SizedBox(height: 14),
          RepaintBoundary(child: _buildNothingGlyphAppearanceSection(context)),
        ],
      );
    } else if (_selectedCategory == 'Security') {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          mainContainer,
          const SizedBox(height: 16),
          RepaintBoundary(child: _buildSecurityPill(context)),
          const SizedBox(height: 12),
          RepaintBoundary(child: _buildBiometricUnlockTile(context, onRefresh: setState)),
          const SizedBox(height: 12),
          RepaintBoundary(child: _buildLockscreenPrivacyTile(context, onRefresh: setState)),
          const SizedBox(height: 12),
          RepaintBoundary(child: _buildBatteryExemptionTile(context)),
        ],
      );
    } else if (_selectedCategory == 'Notifications') {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          mainContainer,
          const SizedBox(height: 16),
          RepaintBoundary(child: _buildNotificationSettingsContent(context, onRefresh: setState)),
        ],
      );
    }

    return mainContainer;
  }

  // ── Accounts & Integrations sheet ──────────────────────────────────────────
  void _showAccountsIntegrationsSheet(BuildContext context, WidgetRef ref) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        final isDark = Theme.of(sheetCtx).brightness == Brightness.dark;
        return Container(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(sheetCtx).size.height * 0.90),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF000000) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border.all(color: isDark ? Colors.white10 : const Color(0xFFE2E8F0)),
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: isDark ? 0.5 : 0.18), blurRadius: 28, offset: const Offset(0, -6))],
          ),
          child: Column(
            children: [
              // Drag handle
              Container(margin: const EdgeInsets.only(top: 12, bottom: 4), width: 44, height: 4,
                decoration: BoxDecoration(color: isDark ? Colors.white24 : const Color(0xFFCBD5E1), borderRadius: BorderRadius.circular(2))),
              // Header
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                child: Row(
                  children: [
                    Container(padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(color: const Color(0xFF06B6D4).withValues(alpha: 0.15), borderRadius: BorderRadius.circular(12)),
                      child: const Icon(Icons.link_rounded, color: Color(0xFF06B6D4), size: 20)),
                    const SizedBox(width: 12),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Accounts & Integrations', style: GoogleFonts.ubuntu(fontWeight: FontWeight.w800, fontSize: 16, color: isDark ? Colors.white : const Color(0xFF0F172A))),
                      Text('Cloud, AI keys & developer connections', style: GoogleFonts.ubuntu(fontSize: 11, color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B))),
                    ])),
                    IconButton(icon: Icon(Icons.close_rounded, color: isDark ? Colors.white70 : Colors.black54, size: 20), onPressed: () => Navigator.pop(sheetCtx)),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    RepaintBoundary(child: _buildGoogleCloudSyncCard(context)),
                    const SizedBox(height: 14),
                    RepaintBoundary(child: _buildLocalDatabaseBackupCard(context)),
                    const SizedBox(height: 14),
                    const RepaintBoundary(child: AiKeysByokCard()),
                    const SizedBox(height: 14),
                    const RepaintBoundary(child: GitHubConnectionCard()),
                  ]),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ── Appearance & Sound sheet ────────────────────────────────────────────────
  void _showAppearanceSoundSheet(BuildContext context, WidgetRef ref) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        final isDark = Theme.of(sheetCtx).brightness == Brightness.dark;
        return Container(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(sheetCtx).size.height * 0.92),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF000000) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border.all(color: isDark ? Colors.white10 : const Color(0xFFE2E8F0)),
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: isDark ? 0.5 : 0.18), blurRadius: 28, offset: const Offset(0, -6))],
          ),
          child: Column(
            children: [
              Container(margin: const EdgeInsets.only(top: 12, bottom: 4), width: 44, height: 4,
                decoration: BoxDecoration(color: isDark ? Colors.white24 : const Color(0xFFCBD5E1), borderRadius: BorderRadius.circular(2))),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                child: Row(
                  children: [
                    Container(padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(color: VelvetColors.coralPeach.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(12)),
                      child: const Icon(Icons.palette_rounded, color: VelvetColors.coralPeach, size: 20)),
                    const SizedBox(width: 12),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Appearance', style: GoogleFonts.ubuntu(fontWeight: FontWeight.w800, fontSize: 16, color: isDark ? Colors.white : const Color(0xFF0F172A))),
                      Text('Theme, fonts, widgets, quick settings & shortcuts', style: GoogleFonts.ubuntu(fontSize: 11, color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B))),
                    ])),
                    IconButton(icon: Icon(Icons.close_rounded, color: isDark ? Colors.white70 : Colors.black54, size: 20), onPressed: () => Navigator.pop(sheetCtx)),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    RepaintBoundary(child: _buildThemeAccentCard(context)),
                    const SizedBox(height: 14),
                    RepaintBoundary(child: _buildTypographySelector(context)),
                    const SizedBox(height: 12),
                    RepaintBoundary(child: _buildAppLogoSelector(context)),
                    const SizedBox(height: 12),
                    RepaintBoundary(child: _buildHomeScreenWidgetTile(context)),
                    const SizedBox(height: 12),
                    RepaintBoundary(child: _buildQuickSettingsTileItem(context)),
                    const SizedBox(height: 12),
                    RepaintBoundary(child: _buildDynamicShortcutsItem(context)),
                    const SizedBox(height: 12),
                    RepaintBoundary(child: _buildNothingGlyphAppearanceSection(context)),
                    const SizedBox(height: 12),
                    RepaintBoundary(child: _buildOptionalFeatureToggles(context)),
                  ]),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ── Security & Privacy sheet ────────────────────────────────────────────────
  void _showSecurityPrivacySheet(BuildContext context, WidgetRef ref) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        final isDark = Theme.of(sheetCtx).brightness == Brightness.dark;
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Container(
              constraints: BoxConstraints(maxHeight: MediaQuery.of(sheetCtx).size.height * 0.90),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF000000) : Colors.white,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                border: Border.all(color: isDark ? Colors.white10 : const Color(0xFFE2E8F0)),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: isDark ? 0.5 : 0.18), blurRadius: 28, offset: const Offset(0, -6))],
              ),
              child: Column(
                children: [
                  Container(margin: const EdgeInsets.only(top: 12, bottom: 4), width: 44, height: 4,
                    decoration: BoxDecoration(color: isDark ? Colors.white24 : const Color(0xFFCBD5E1), borderRadius: BorderRadius.circular(2))),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    child: Row(
                      children: [
                        Container(padding: const EdgeInsets.all(9),
                          decoration: BoxDecoration(color: Colors.green.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
                          child: const Icon(Icons.security_rounded, color: Colors.green, size: 20)),
                        const SizedBox(width: 12),
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('Security & Privacy', style: GoogleFonts.ubuntu(fontWeight: FontWeight.w800, fontSize: 16, color: isDark ? Colors.white : const Color(0xFF0F172A))),
                          Text('Biometrics, encryption, screen guard & battery', style: GoogleFonts.ubuntu(fontSize: 11, color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B))),
                        ])),
                        IconButton(icon: Icon(Icons.close_rounded, color: isDark ? Colors.white70 : Colors.black54, size: 20), onPressed: () => Navigator.pop(sheetCtx)),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        RepaintBoundary(child: _buildSecurityPill(context)),
                        const SizedBox(height: 12),
                        RepaintBoundary(child: _buildBiometricUnlockTile(context, onRefresh: setSheetState)),
                        const SizedBox(height: 12),
                        _buildSettingItem(context,
                          icon: Icons.admin_panel_settings_rounded,
                          title: 'Secure Settings Access',
                          subtitle: 'Require fingerprint or device lock to open Settings',
                          trailing: Switch(
                            value: _settingsBiometricsEnabled,
                            activeThumbColor: VelvetColors.mint,
                            onChanged: (val) async {
                              final secureStorage = ref.read(secureStorageProvider);
                              final prefs = ref.read(sharedPreferencesProvider);
                              if (val) {
                                final auth = LocalAuthentication();
                                final supported = await auth.canCheckBiometrics ||
                                    await auth.isDeviceSupported();
                                if (!supported) {
                                  if (context.mounted) {
                                    GlassSnackBar.show(
                                      context,
                                      'No fingerprint or device lock configured.',
                                    );
                                  }
                                  return;
                                }
                                final ok = await auth.authenticate(
                                  localizedReason: 'Confirm identity to lock Settings',
                                  options: const AuthenticationOptions(
                                    biometricOnly: false,
                                    stickyAuth: true,
                                    useErrorDialogs: true,
                                  ),
                                );
                                if (!ok) return;
                              }
                              await secureStorage.setSettingsBiometricsEnabled(val);
                              await prefs.setBool('velvet_settings_biometrics_enabled', val);
                              _settingsUnlockedThisVisit = true;
                              setSheetState(() => _settingsBiometricsEnabled = val);
                              setState(() => _settingsBiometricsEnabled = val);
                              if (context.mounted) {
                                GlassSnackBar.show(
                                  context,
                                  val
                                      ? 'Settings access locked with biometrics'
                                      : 'Settings biometric lock disabled',
                                );
                              }
                            },
                          ),
                        ),
                        const SizedBox(height: 12),
                        _buildSettingItem(context,
                          icon: Icons.shield_rounded,
                          title: 'Screen Privacy & Anti-Snooping',
                          subtitle: 'Blocks screen recordings, snooping, and keeps memory safe',
                          onTap: () { Navigator.pop(sheetCtx); AntiForensicsDialog.show(context); },
                          trailing: Icon(Icons.arrow_forward_ios_rounded, size: 14, color: VelvetColors.iconColor(context))),
                        _buildLockscreenPrivacyTile(context, onRefresh: setSheetState),
                        const SizedBox(height: 12),
                        _buildSettingItem(context,
                          icon: Icons.lock_outline_rounded,
                          title: 'Encryption & Privacy Details',
                          subtitle: 'See how your notes and projects stay locked on your device',
                          onTap: () { Navigator.pop(sheetCtx); _showTechnicalSecurityModal(context); },
                          trailing: Icon(Icons.arrow_forward_ios_rounded, size: 14, color: VelvetColors.iconColor(context))),
                        const SizedBox(height: 12),
                        RepaintBoundary(child: _buildBatteryExemptionTile(context)),
                        const SizedBox(height: 12),
                        // ── Haptic feedback toggle ─────────────────────────
                        _buildSettingItem(ctx,
                          icon: Icons.vibration_rounded,
                          title: 'Haptic Feedback',
                          subtitle: 'Tactile vibration pulses on taps, swipes and actions',
                          trailing: Switch(
                            value: _hapticsEnabled,
                            activeThumbColor: VelvetColors.mint,
                            onChanged: (val) {
                              setSheetState(() => _hapticsEnabled = val);
                              setState(() => _hapticsEnabled = val);
                              // Update singleton and persist to SharedPrefs
                              HapticService().setEnabled(val);
                              if (val) HapticService().lightTap();
                            },
                          ),
                        ),
                        const SizedBox(height: 20),
                        // ── GDPR Art. 17 / DPDPA §12 — Right to Erasure ──
                        Divider(color: isDark ? Colors.white10 : const Color(0xFFE2E8F0), thickness: 1),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: const Color(0xFFDC2626).withValues(alpha: isDark ? 0.08 : 0.04),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: const Color(0xFFDC2626).withValues(alpha: 0.25)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.delete_forever_rounded, color: Color(0xFFEF4444), size: 18),
                                  const SizedBox(width: 8),
                                  Text('Privacy & Data Rights',
                                    style: GoogleFonts.ubuntu(fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFFEF4444))),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Under GDPR Act & DPDPA, you have the right to erase all your personal data from this device at any time.',
                                style: GoogleFonts.ubuntu(fontSize: 11, color: isDark ? const Color(0xFFCBD5E1) : const Color(0xFF475569), height: 1.5),
                              ),
                              const SizedBox(height: 12),
                              SizedBox(
                                width: double.infinity,
                                child: ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFFDC2626),
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(vertical: 12),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                  ),
                                  icon: const Icon(Icons.delete_sweep_rounded, size: 18),
                                  label: const Text('Delete All My Data', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                  onPressed: () async {
                                    // Close the sheet first so the dialog has a clean root context
                                    Navigator.pop(sheetCtx);
                                    unawaited(Future.delayed(const Duration(milliseconds: 300), () async {
                                      if (!context.mounted) return;
                                      final erased = await DataErasureService.showConfirmAndErase(context, ref);
                                      if (erased && context.mounted) {
                                        GlassSnackBar.show(context, 'All data erased. Please restart the app.');
                                      }
                                    }));
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),
                      ]),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // ── Culture & Language sheet ────────────────────────────────────────────────
  void _showCultureLanguageSheet(BuildContext context, WidgetRef ref) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        final isDark = Theme.of(sheetCtx).brightness == Brightness.dark;
        return Container(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(sheetCtx).size.height * 0.90),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF000000) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border.all(color: isDark ? Colors.white10 : const Color(0xFFE2E8F0)),
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: isDark ? 0.5 : 0.18), blurRadius: 28, offset: const Offset(0, -6))],
          ),
          child: Column(
            children: [
              Container(margin: const EdgeInsets.only(top: 12, bottom: 4), width: 44, height: 4,
                decoration: BoxDecoration(color: isDark ? Colors.white24 : const Color(0xFFCBD5E1), borderRadius: BorderRadius.circular(2))),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                child: Row(
                  children: [
                    Container(padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(color: VelvetColors.periwinkle.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(12)),
                      child: const Icon(Icons.language_rounded, color: VelvetColors.periwinkle, size: 20)),
                    const SizedBox(width: 12),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Culture & Language', style: GoogleFonts.ubuntu(fontWeight: FontWeight.w800, fontSize: 16, color: isDark ? Colors.white : const Color(0xFF0F172A))),
                      Text('Gita guidance, app language & regional settings', style: GoogleFonts.ubuntu(fontSize: 11, color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B))),
                    ])),
                    IconButton(icon: Icon(Icons.close_rounded, color: isDark ? Colors.white70 : Colors.black54, size: 20), onPressed: () => Navigator.pop(sheetCtx)),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    RepaintBoundary(child: _buildGitaGuidanceSection(context)),
                    const SizedBox(height: 12),
                    RepaintBoundary(child: _buildLanguageSettingItem(context)),
                  ]),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showNotificationsControlSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        final isDark = Theme.of(sheetCtx).brightness == Brightness.dark;
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(sheetCtx).size.height * 0.88,
              ),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF000000) : Colors.white,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                border: Border.all(
                  color: isDark ? Colors.white10 : const Color(0xFFE2E8F0),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.5 : 0.18),
                    blurRadius: 28,
                    offset: const Offset(0, -6),
                  ),
                ],
              ),
              child: Column(
                children: [
                  // Drag handle
                  Container(
                    margin: const EdgeInsets.only(top: 12, bottom: 4),
                    width: 44,
                    height: 4,
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white24 : const Color(0xFFCBD5E1),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  // Header
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(9),
                          decoration: BoxDecoration(
                            color: VelvetColors.coralPeach.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(Icons.notifications_active_rounded, color: VelvetColors.coralPeach, size: 20),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Notifications Control',
                                style: GoogleFonts.ubuntu(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 16,
                                  color: isDark ? Colors.white : const Color(0xFF0F172A),
                                ),
                              ),
                              Text(
                                'Reminders, quiet hours & daily schedule',
                                style: GoogleFonts.ubuntu(
                                  fontSize: 11,
                                  color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: Icon(Icons.close_rounded, color: isDark ? Colors.white70 : Colors.black54, size: 20),
                          onPressed: () => Navigator.pop(sheetCtx),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  // Content — pass setSheetState so toggles/freq refresh the sheet UI
                  Expanded(
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                      child: _buildNotificationSettingsContent(context, onRefresh: setSheetState),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  /// [onRefresh] is the sheet's StateSetter — must be called alongside [setState]
  /// so the bottom sheet UI updates immediately when toggles change.
  Widget _buildNotificationSettingsContent(BuildContext context, {StateSetter? onRefresh}) {
    void refresh(VoidCallback fn) {
      setState(fn);
      onRefresh?.call(fn);
    }
    return Column(
      children: [
        FutureBuilder<bool>(
          future: NotificationService().canScheduleExactAlarms(),
          builder: (ctx, snap) {
            final granted = snap.data ?? true;
            if (granted) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _buildSettingItem(
                context,
                icon: Icons.alarm_on_rounded,
                title: 'Exact Alarm Permission',
                subtitle: 'Required on Android 13+ so reminders fire on time without 1h delay',
                trailing: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: VelvetColors.coralPeach,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: () async {
                    await NotificationService().requestPermissions();
                    onRefresh?.call(() {});
                  },
                  child: const Text('Allow', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
                ),
              ),
            );
          },
        ),
        _buildSettingItem(
          context,
          icon: Icons.notifications_active_rounded,
          title: 'Master Push Notifications',
          subtitle: 'Enable or pause all app alerts and reminders',
          trailing: Switch(
            value: _masterNotifications,
            onChanged: (val) async {
              // Capture messenger BEFORE any await so snackbar always fires
              // regardless of whether the sheet context is still mounted.
              final messenger = ScaffoldMessenger.maybeOf(context);
              final prefs = ref.read(sharedPreferencesProvider);
              await prefs.setBool('notifications_master_enabled', val);
              refresh(() => _masterNotifications = val);

              // Show snackbar immediately — don't wait for scheduler
              final snackMsg = val ?'Push Notifications Active' : 'All Notifications Paused';
              if (context.mounted) {
                GlassSnackBar.show(context, snackMsg);
              } else if (messenger != null) {
                GlassSnackBar.showFromMessenger(messenger, snackMsg);
              }

              // Run schedule changes in background — UI is already updated
              final notifService = NotificationService();
              if (!val) {
                unawaited(notifService.cancelAllNotifications());
              } else {
                // Request exact-alarm permission if not yet granted — opens
                // the system "Alarms & Reminders" settings page on Android 12+.
                unawaited(notifService.requestPermissions());
                final secureStorage = ref.read(secureStorageProvider);
                final username = await secureStorage.getUsername() ?? 'Explorer';
                unawaited(notifService.refreshDailySchedules(
                  username: username,
                  activeProjectNames: ['Pariyojana Workspace'],
                  hasUnpublishedPapers: false,
                  hasActiveJobs: false,
                  startHour: _dailyNotifFrequency == 1 ? _exactReminderHour : _startHour,
                  endHour: _endHour,
                  dailyFrequency: _dailyNotifFrequency,
                  exactMinute: _dailyNotifFrequency == 1 ? _exactReminderMinute : 0,
                ));
              }
            },
            activeThumbColor: VelvetColors.coralPeach,
            activeTrackColor: VelvetColors.coralPeach.withValues(alpha: 0.5),
          ),
        ),
        const SizedBox(height: 12),
        _buildSettingItem(
          context,
          icon: Icons.volume_up_rounded,
          title: 'Alert Sounds & Vibration',
          subtitle: 'Play melodic chimes and haptic pulses on incoming alerts',
          trailing: Switch(
            value: _notificationSounds,
            onChanged: (val) async {
              final prefs = ref.read(sharedPreferencesProvider);
              await prefs.setBool('notification_sounds_enabled', val);
              refresh(() => _notificationSounds = val);
            },
            activeThumbColor: VelvetColors.coralPeach,
            activeTrackColor: VelvetColors.coralPeach.withValues(alpha: 0.5),
          ),
        ),
        const SizedBox(height: 12),
        _buildSettingItem(
          context,
          icon: Icons.wb_sunny_rounded,
          title: 'Morning Progress Briefing',
          subtitle: 'Daily morning summary of active goals, streaks & deadlines',
          trailing: Switch(
            value: _dailyProgressNotif,
            onChanged: (val) async {
              final prefs = ref.read(sharedPreferencesProvider);
              await prefs.setBool('daily_progress_notification_enabled', val);
              refresh(() => _dailyProgressNotif = val);
            },
            activeThumbColor: VelvetColors.coralPeach,
            activeTrackColor: VelvetColors.coralPeach.withValues(alpha: 0.5),
          ),
        ),
        const SizedBox(height: 12),
        _buildSettingItem(
          context,
          icon: Icons.lightbulb_outline,
          title: 'Idea Vault Reminders',
          subtitle: 'Nudge when no new ideas captured in 3 days',
          trailing: Switch(
            value: _notifyIdea,
            onChanged: (val) async {
              final secureStorage = ref.read(secureStorageProvider);
              final prefs = ref.read(sharedPreferencesProvider);
              await secureStorage.setNotifyIdeaVault(val);
              unawaited(prefs.setBool('velvet_notify_idea_vault', val));
              refresh(() => _notifyIdea = val);
              if (context.mounted) GlassSnackBar.show(context, val ?'Idea Vault Reminders Enabled' : 'Idea Reminders Disabled');
            },
            activeThumbColor: VelvetColors.coralPeach,
            activeTrackColor: VelvetColors.coralPeach.withValues(alpha: 0.5),
          ),
        ),
        const SizedBox(height: 12),
        _buildSettingItem(
          context,
          icon: Icons.warning_amber_rounded,
          title: 'Project Stale Alerts',
          subtitle: 'Nudge when active projects stagnate for 7+ days',
          trailing: Switch(
            value: _notifyProject,
            onChanged: (val) async {
              final secureStorage = ref.read(secureStorageProvider);
              final prefs = ref.read(sharedPreferencesProvider);
              await secureStorage.setNotifyProjectStale(val);
              unawaited(prefs.setBool('velvet_notify_project_stale', val));
              refresh(() => _notifyProject = val);
              if (context.mounted) GlassSnackBar.show(context, val ?'Project Stale Alerts Enabled' : 'Project Alerts Disabled');
            },
            activeThumbColor: VelvetColors.coralPeach,
            activeTrackColor: VelvetColors.coralPeach.withValues(alpha: 0.5),
          ),
        ),
        const SizedBox(height: 12),
        _buildSettingItem(
          context,
          icon: Icons.assignment_late_outlined,
          title: 'Research Paper Stall Alerts',
          subtitle: 'Nudge when papers stall in Preliminary Upload',
          trailing: Switch(
            value: _notifyPaper,
            onChanged: (val) async {
              final secureStorage = ref.read(secureStorageProvider);
              final prefs = ref.read(sharedPreferencesProvider);
              await secureStorage.setNotifyResearchPaper(val);
              unawaited(prefs.setBool('velvet_notify_research_paper', val));
              refresh(() => _notifyPaper = val);
              if (context.mounted) GlassSnackBar.show(context, val ?'Research Stall Alerts Enabled' : 'Research Alerts Disabled');
            },
            activeThumbColor: VelvetColors.coralPeach,
            activeTrackColor: VelvetColors.coralPeach.withValues(alpha: 0.5),
          ),
        ),
        const SizedBox(height: 12),
        _buildSettingItem(
          context,
          icon: Icons.mail_outline,
          title: 'Job Follow-up Nudges',
          subtitle: 'Nudge when outreach follow-ups are due',
          trailing: Switch(
            value: _notifyJob,
            onChanged: (val) async {
              final secureStorage = ref.read(secureStorageProvider);
              final prefs = ref.read(sharedPreferencesProvider);
              await secureStorage.setNotifyJobApplication(val);
              unawaited(prefs.setBool('velvet_notify_job_application', val));
              refresh(() => _notifyJob = val);
              if (context.mounted) GlassSnackBar.show(context, val ?'Job Follow-up Alerts Enabled' : 'Job Follow-up Disabled');
            },
            activeThumbColor: VelvetColors.coralPeach,
            activeTrackColor: VelvetColors.coralPeach.withValues(alpha: 0.5),
          ),
        ),
        const SizedBox(height: 12),
        _buildSettingItem(
          context,
          icon: Icons.access_time_filled_rounded,
          title: 'Notification Time Window',
          subtitle: 'Daily quiet hours & alert schedule (${_formatHour(_startHour)} – ${_formatHour(_endHour)})',
          trailing: GestureDetector(
            onTap: () => _showNotificationTimePicker(context, onRefresh: onRefresh),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: VelvetColors.coralPeach.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: VelvetColors.coralPeach.withValues(alpha: 0.4)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${_formatHour(_startHour)} – ${_formatHour(_endHour)}',
                    style: TextStyle(color: VelvetColors.textPrimary(context), fontWeight: FontWeight.w600, fontSize: 12),
                  ),
                  const SizedBox(width: 4),
                  Icon(Icons.edit_rounded, color: VelvetColors.iconColor(context), size: 14),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        _buildSettingItem(
          context,
          icon: Icons.notifications_active_rounded,
          title: 'Daily Reminder Frequency',
          subtitle: 'Receive $_dailyNotifFrequency focus reminder${_dailyNotifFrequency > 1 ? 's' : ''}/day evenly spaced',
          trailing: GestureDetector(
            onTap: () => _showNotificationFrequencyPicker(context, onRefresh: onRefresh),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: VelvetColors.coralPeach.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: VelvetColors.coralPeach.withValues(alpha: 0.4)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '$_dailyNotifFrequency / day',
                    style: TextStyle(color: VelvetColors.textPrimary(context), fontWeight: FontWeight.bold, fontSize: 12),
                  ),
                  const SizedBox(width: 4),
                  Icon(Icons.tune_rounded, color: VelvetColors.iconColor(context), size: 14),
                ],
              ),
            ),
          ),
        ),
        if (_dailyNotifFrequency > 1) ...[
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: VelvetColors.coralPeach.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: VelvetColors.coralPeach.withValues(alpha: 0.25)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.schedule_rounded, size: 16, color: VelvetColors.coralPeach),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Daily alert slots: ${_formatScheduledTimes(_dailyNotifFrequency, _startHour, _endHour).join(" • ")}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: VelvetColors.textPrimary(context),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
        // When frequency = 1, show exact time picker for that single reminder
        if (_dailyNotifFrequency == 1) ...[
          const SizedBox(height: 12),
          _buildSettingItem(
            context,
            icon: Icons.alarm_rounded,
            title: 'Reminder Time ⏰',
            subtitle: 'Exact time for your single daily reminder',
            trailing: GestureDetector(
              onTap: () => _showExactTimePicker(context, onRefresh: onRefresh),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: VelvetColors.periwinkle.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: VelvetColors.periwinkle.withValues(alpha: 0.5)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      TimeOfDay(hour: _exactReminderHour, minute: _exactReminderMinute).format(context),
                      style: const TextStyle(color: VelvetColors.periwinkle, fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                    const SizedBox(width: 4),
                    const Icon(Icons.edit_rounded, color: VelvetColors.periwinkle, size: 14),
                  ],
                ),
              ),
            ),
          ),
        ],
        const SizedBox(height: 12),
        _buildSettingItem(
          context,
          icon: Icons.shield_moon_rounded,
          title: 'Streak Emergency Alerts',
          subtitle: 'Escalating urgency alerts 2h & 30m before midnight when streak is at risk',
          trailing: Switch(
            value: _streakEmergencyEnabled,
            onChanged: (val) async {
              final prefs = ref.read(sharedPreferencesProvider);
              await prefs.setBool('streak_emergency_enabled', val);
              refresh(() => _streakEmergencyEnabled = val);
              if (val) {
                await StreakEmergencyService.register();
              } else {
                await StreakEmergencyService.cancel();
              }
              if (context.mounted) {
                GlassSnackBar.show(context, val ?'Streak Emergency Alerts Active' : 'Streak Emergency Alerts Paused');
              }
            },
            activeThumbColor: VelvetColors.coralPeach,
            activeTrackColor: VelvetColors.coralPeach.withValues(alpha: 0.5),
          ),
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: () async {
            await NotificationService().openAppNotificationSettings();
          },
          icon: const Icon(Icons.notifications_outlined, size: 16),
          label: const Text('Open Android Notification Settings'),
          style: OutlinedButton.styleFrom(
            foregroundColor: VelvetColors.textPrimary(context),
            side: BorderSide(color: VelvetColors.border(context)),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
          ),
        ),
      ],
    );
  }

  void _showNotificationFrequencyPicker(BuildContext context, {StateSetter? onRefresh}) {
    int tempFreq = _dailyNotifFrequency;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (modalCtx, setModalState) => Container(
          decoration: BoxDecoration(
            color: VelvetColors.surface(context),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: Border.all(color: VelvetColors.border(context)),
          ),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Daily Reminder Frequency ⏰',
                style: TextStyle(
                  fontFamily: GoogleFonts.ubuntu().fontFamily,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: VelvetColors.textPrimary(context),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Max 4 reminders per day. Reminders are evenly spaced between ${_formatHour(_startHour)} and ${_formatHour(_endHour)} without stacking.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.5, color: VelvetColors.textSecondary(context)),
              ),
              const SizedBox(height: 20),
              // 4 large tiles — 1, 2, 3, 4 per day
              Row(
                children: List.generate(4, (index) {
                  final count = index + 1;
                  final isSelected = tempFreq == count;
                  final labels = ['Once a day', 'Twice a day', '3× a day', '4× a day'];
                  final icons = [Icons.alarm_rounded, Icons.filter_2_rounded, Icons.filter_3_rounded, Icons.filter_4_rounded];
                  return Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(right: index < 3 ? 8.0 : 0),
                      child: GestureDetector(
                        onTap: () => setModalState(() => tempFreq = count),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
                          decoration: BoxDecoration(
                            color: isSelected ? VelvetColors.coralPeach : VelvetColors.cardSurface(context),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: isSelected ? VelvetColors.coralPeach : VelvetColors.border(context),
                              width: isSelected ? 2 : 1,
                            ),
                            boxShadow: isSelected ? [
                              BoxShadow(
                                color: VelvetColors.coralPeach.withValues(alpha: 0.3),
                                blurRadius: 8,
                                offset: const Offset(0, 3),
                              ),
                            ] : null,
                          ),
                          child: Column(
                            children: [
                              Icon(icons[index], size: 22, color: isSelected ? Colors.white : VelvetColors.iconColor(context)),
                              const SizedBox(height: 6),
                              Text(
                                '$count',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w900,
                                  color: isSelected ? Colors.white : VelvetColors.textPrimary(context),
                                ),
                              ),
                              Text(
                                labels[index],
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w600,
                                  color: isSelected ? Colors.white70 : VelvetColors.textSecondary(context),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(ctx),
                      style: OutlinedButton.styleFrom(
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () async {
                        final secureStorage = ref.read(secureStorageProvider);
                        final prefs = ref.read(sharedPreferencesProvider);
                        await secureStorage.setNotificationDailyFrequency(tempFreq);
                        await prefs.setInt('pariyojana_notif_daily_frequency', tempFreq);
                        if (mounted) {
                          setState(() => _dailyNotifFrequency = tempFreq);
                          // Also refresh the parent notification sheet so the label
                          // updates immediately without reopening the sheet.
                          onRefresh?.call(() {});
                        }
                        if (ctx.mounted) {
                          Navigator.pop(ctx);
                        }

                        // Trigger instant schedule refresh
                        try {
                          final notifService = NotificationService();
                          final username = await secureStorage.getUsername() ?? 'Explorer';
                          await notifService.refreshDailySchedules(
                            username: username,
                            activeProjectNames: ['Pariyojana Workspace'],
                            hasUnpublishedPapers: false,
                            hasActiveJobs: false,
                            startHour: tempFreq == 1 ? _exactReminderHour : _startHour,
                            endHour: _endHour,
                            dailyFrequency: tempFreq,
                            exactMinute: tempFreq == 1 ? _exactReminderMinute : 0,
                          );
                        } catch (_) {}

                        if (mounted) {
                          GlassSnackBar.show(this.context, '⏰ Updated: $tempFreq reminder(s)/day scheduled');
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: VelvetColors.coralPeach,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      child: const Text('Save Frequency', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStreamlinedGuidesSection(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final guides = <(IconData, Color, String, String, VoidCallback)>[
      (
        Icons.explore_rounded,
        VelvetColors.periwinkle,
        'Feature Compass',
        'Step-by-step tool guide',
        () => FeatureExplainerSheet.show(context),
      ),
      (
        Icons.hub_rounded,
        VelvetColors.coralPeach,
        'Connections',
        'How everything connects',
        _showIntroGuideSheet,
      ),
      (
        Icons.rocket_launch_rounded,
        const Color(0xFF10B981),
        'What\'s New',
        'Latest updates & fixes',
        () => WhatsNewDialog.showManual(context),
      ),
      (
        Icons.dashboard_customize_rounded,
        const Color(0xFF06B6D4),
        'Home Widget',
        '2x2 & 4x1 launcher pin',
        () => _showHomeScreenWidgetGuide(context),
      ),
      (
        Icons.alt_route_rounded,
        const Color(0xFFF59E0B),
        'Journey Map',
        'Ideas → Projects → Research → Jobs',
        () => WorkflowJourneyModal.show(context),
      ),
      (
        Icons.touch_app_rounded,
        const Color(0xFFA855F7),
        'Shortcuts',
        'Gestures, tiles & security',
        () => ShortcutsCheatSheetModal.show(context),
      ),
    ];

    return Column(
      children: [
        Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF111114) : Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isDark ? Colors.white10 : const Color(0xFFE4E4E7),
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Column(
              children: List.generate(guides.length, (i) {
                final (icon, accent, title, subtitle, onTap) = guides[i];
                final isLast = i == guides.length - 1;
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: onTap,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          child: Row(
                            children: [
                              Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: accent.withValues(alpha: isDark ? 0.16 : 0.11),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(icon, size: 18, color: accent),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      title,
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                        color: VelvetColors.textPrimary(context),
                                      ),
                                    ),
                                    const SizedBox(height: 1),
                                    Text(
                                      subtitle,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: VelvetColors.textSecondary(context),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(
                                Icons.chevron_right_rounded,
                                size: 18,
                                color: VelvetColors.textSecondary(context).withValues(alpha: 0.65),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (!isLast)
                      Divider(
                        height: 1,
                        thickness: 1,
                        indent: 62,
                        endIndent: 14,
                        color: isDark ? Colors.white10 : const Color(0xFFF1F5F9),
                      ),
                  ],
                );
              }),
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Compact Replay Interactive Tours card
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF111114) : Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isDark ? Colors.white10 : const Color(0xFFE4E4E7),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.school_rounded, color: VelvetColors.coralPeach, size: 18),
                  const SizedBox(width: 8),
                  Text(
                    'Replay Tab Tours',
                    style: TextStyle(
                      fontFamily: GoogleFonts.ubuntu().fontFamily,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: VelvetColors.textPrimary(context),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  children: [
                    _tourChip(context, 'Blueprint & Flappy Bird', const Color(0xFFFF9100), () => context.push('/onboarding')),
                    const SizedBox(width: 6),
                    _tourChip(context, 'Ideas', VelvetColors.coralPeach, () => IdeaVaultTour.showManual(context)),
                    const SizedBox(width: 6),
                    _tourChip(context, 'Projects', VelvetColors.mint, () => TabTour.showManual(AppTab.projects, context)),
                    const SizedBox(width: 6),
                    _tourChip(context, 'Research', VelvetColors.periwinkle, () => TabTour.showManual(AppTab.research, context)),
                    const SizedBox(width: 6),
                    _tourChip(context, 'Jobs', VelvetColors.clayTan, () => TabTour.showManual(AppTab.jobs, context)),
                    const SizedBox(width: 6),
                    _tourChip(context, 'Settings', const Color(0xFFFF006E), () => TabTour.showManual(AppTab.settings, context)),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),


      ],
    );
  }

  Widget _tourChip(BuildContext context, String label, Color color, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withValues(alpha: 0.6), width: 1.2),
        ),
        child: Text(
          label,
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: color),
        ),
      ),
    );
  }

  Widget _buildGitaGuidanceSection(BuildContext context) {
    return _buildSettingItem(
      context,
      icon: Icons.wb_sunny_rounded,
      title: 'Bhagavad Gita Startup Shloka',
      subtitle: 'Display sacred Gita guidance & reflection when app opens',
      trailing: Consumer(
        builder: (context, ref, _) {
          final isEnabled = ref.watch(gitaShlokaEnabledProvider);
          return Switch.adaptive(
            value: isEnabled,
            activeThumbColor: VelvetColors.coralPeach,
            onChanged: (val) {
              ref.read(gitaShlokaEnabledProvider.notifier).toggle(val);
            },
          );
        },
      ),
    );
  }

  Widget _buildLanguageSettingItem(BuildContext context) {
    return _buildSettingItem(
      context,
      icon: Icons.language,
      title: 'App Language & Localization',
      subtitle: 'Switch via Google Translate (${kSupportedLanguages.length} languages)',
      trailing: GestureDetector(
        onTap: () => _showLanguagePicker(context, ref),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: VelvetColors.coralPeach.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: VelvetColors.coralPeach.withValues(alpha: 0.4)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _getCurrentLanguageName(ref.watch(languageProvider)),
                style: TextStyle(
                  color: VelvetColors.textPrimary(context),
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
              const SizedBox(width: 4),
              Icon(Icons.arrow_drop_down, color: VelvetColors.iconColor(context), size: 18),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildVaultLogoutCard(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFEF4444).withValues(alpha: isDark ? 0.08 : 0.05),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFFEF4444).withValues(alpha: isDark ? 0.35 : 0.25),
          width: 1.2,
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFEF4444).withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.lock_outline_rounded, color: Color(0xFFEF4444), size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Lock & Exit Vault',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    color: VelvetColors.textPrimary(context),
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Secures database encryption and ends session',
                  style: TextStyle(fontSize: 11.5, color: VelvetColors.textSecondary(context)),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            ),
            icon: const Icon(Icons.logout_rounded, size: 15),
            label: const Text('Lock Vault', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
            onPressed: () async {
              await ref.read(hapticServiceProvider).mediumImpact();
              if (!context.mounted) return;
              final action = await showModalBottomSheet<String>(
                context: context,
                backgroundColor: Colors.transparent,
                builder: (ctx) => Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: VelvetColors.surface(ctx),
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                    border: Border.all(color: VelvetColors.border(ctx)),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEF4444).withValues(alpha: 0.15),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.lock_rounded, color: Color(0xFFEF4444), size: 32),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Lock Sovereign Vault?',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          color: VelvetColors.textPrimary(ctx),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'This will lock your private workspace right away. You will need your PIN or fingerprint to unlock it again.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 13, color: VelvetColors.textSecondary(ctx), height: 1.4),
                      ),
                      const SizedBox(height: 20),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFEF4444),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          minimumSize: const Size.fromHeight(48),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        icon: const Icon(Icons.lock_rounded, size: 16),
                        label: const Text('Lock Vault Session', style: TextStyle(fontWeight: FontWeight.bold)),
                        onPressed: () => Navigator.pop(ctx, 'lock'),
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFFEF4444),
                          minimumSize: const Size.fromHeight(48),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          side: BorderSide(color: const Color(0xFFEF4444).withValues(alpha: 0.4)),
                        ),
                        icon: const Icon(Icons.logout_rounded, size: 16),
                        label: const Text('Sign Out & Clear Session', style: TextStyle(fontWeight: FontWeight.bold)),
                        onPressed: () => Navigator.pop(ctx, 'logout'),
                      ),
                      const SizedBox(height: 10),
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, 'cancel'),
                        child: Text('Cancel', style: TextStyle(color: VelvetColors.textSecondary(ctx), fontWeight: FontWeight.w600)),
                      ),
                    ],
                  ),
                ),
              );

              if (action == 'lock' && context.mounted) {
                ref.read(authServiceProvider.notifier).lock();
                if (context.mounted) {
                  GoRouter.of(context).go('/pin_login');
                }
              } else if (action == 'logout' && context.mounted) {
                await ref.read(authServiceProvider.notifier).logout();
                await ref.read(userProfileProvider.notifier).clearProfile();
                await TabTour.resetAllTours();
                try { await ref.read(googleBackupServiceProvider).signOut(); } catch (_) {}
                if (context.mounted) {
                  GoRouter.of(context).go('/gateway');
                }
              }
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSampleDataCard(BuildContext context) {
    final isDemoActive = ref.watch(demoWorkspaceActiveProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return _buildSettingItem(
      context,
      icon: isDemoActive ? Icons.cleaning_services_rounded : Icons.dataset_rounded,
      title: isDemoActive ? 'Clear Sample Workspace Data' : 'Load Sample Workspace Data',
      subtitle: isDemoActive
          ? 'Remove seeded demo projects, papers, jobs & ideas'
          : 'Populate Ideas, Projects, Research & Jobs for testing',
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: (isDemoActive ? Colors.amber : VelvetColors.coralPeach)
              .withValues(alpha: isDark ? 0.18 : 0.12),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          isDemoActive ? 'Clear' : 'Load',
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: isDemoActive ? Colors.amber.shade400 : VelvetColors.coralPeach,
          ),
        ),
      ),
      onTap: () async {
        final demo = ref.read(demoWorkspaceServiceProvider);
        if (isDemoActive) {
          final removed = await demo.clearSampleWorkspace();
          ref.invalidate(projectsStreamProvider);
          ref.invalidate(researchPapersStreamProvider);
          ref.invalidate(jobApplicationsStreamProvider);
          if (context.mounted) {
            GlassSnackBar.show(context, 'Cleared $removed sample items');
          }
        } else {
          final added = await demo.seedSampleWorkspace();
          ref.invalidate(projectsStreamProvider);
          ref.invalidate(researchPapersStreamProvider);
          ref.invalidate(jobApplicationsStreamProvider);
          if (context.mounted) {
            GlassSnackBar.show(context, 'Loaded $added sample items across all tabs');
          }
        }
      },
    );
  }

  Widget _buildFeedbackAndDiagnosticsCard(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: VelvetColors.coralPeach.withValues(alpha: isDark ? 0.08 : 0.06),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: VelvetColors.coralPeach.withValues(alpha: isDark ? 0.35 : 0.25),
          width: 1.2,
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: VelvetColors.coralPeach.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.mark_email_unread_rounded, color: VelvetColors.coralPeach, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        'Feedback & Bug Report',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w900,
                          color: VelvetColors.textPrimary(context),
                          letterSpacing: -0.2,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: VelvetColors.mint.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        '2/day',
                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: VelvetColors.mint),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  'Send in-app message to developer (pariyojanaofficial2026@gmail.com)',
                  style: TextStyle(fontSize: 11, color: VelvetColors.textSecondary(context)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: VelvetColors.coralPeach,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            ),
            icon: const Icon(Icons.send_rounded, size: 14),
            label: const Text('Contact', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
            onPressed: () {
              ref.read(hapticServiceProvider).lightTap();
              FormSubmitFeedbackModal.show(context);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSettingItem(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    Widget? trailing,
    VoidCallback? onTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF111114) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? Colors.white10 : const Color(0xFFE4E4E7),
        ),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1A1A1F) : const Color(0xFFF4F4F5),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    icon,
                    color: isDark ? const Color(0xFFA1A1AA) : const Color(0xFF3F3F46),
                    size: 19,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TranslatedText(
                        title,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                          letterSpacing: -0.1,
                          color: VelvetColors.textPrimary(context),
                        ),
                      ),
                      const SizedBox(height: 3),
                      TranslatedText(
                        subtitle,
                        style: TextStyle(
                          fontSize: 11.5,
                          height: 1.35,
                          color: VelvetColors.textSecondary(context),
                        ),
                      ),
                    ],
                  ),
                ),
                if (trailing != null) ...[
                  const SizedBox(width: 8),
                  trailing,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNothingGlyphAppearanceSection(BuildContext context) {
    return FutureBuilder<bool>(
      future: GlyphChannel.isNothingPhone(),
      builder: (ctx, snapshot) {
        if (snapshot.data != true) return const SizedBox.shrink();
        return const _NothingPhoneGlyphSettingsTile();
      },
    );
  }

  String _formatHour(int hour) {
    if (hour == 0) return '12 AM';
    if (hour == 12) return '12 PM';
    if (hour < 12) return '$hour AM';
    return '${hour - 12} PM';
  }

  List<String> _formatScheduledTimes(int count, int startHour, int endHour) {
    final clamped = count.clamp(1, 12);
    if (clamped <= 1) return [_formatHour(startHour)];
    final span = (endHour >= startHour) ? (endHour - startHour) : (24 - startHour + endHour);
    final step = span / (clamped - 1);
    final List<String> times = [];
    for (int i = 0; i < clamped; i++) {
      final h = ((startHour + (i * step).round()) % 24);
      times.add(_formatHour(h));
    }
    return times;
  }

  void _showNotificationTimePicker(BuildContext context, {StateSetter? onRefresh}) {
    int tempStart = _startHour;
    int tempEnd = _endHour;

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          return Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: VelvetColors.surface(context),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.access_time_rounded, color: VelvetColors.coralPeach, size: 24),
                    const SizedBox(width: 10),
                    Text(
                      'Notification Quiet Hours',
                      style: TextStyle(
                        fontFamily: GoogleFonts.ubuntu().fontFamily,
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                        color: VelvetColors.textPrimary(context),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Set the active time window for hourly project and career reminders.',
                  style: TextStyle(fontSize: 12, color: VelvetColors.textSecondary(context)),
                ),
                const SizedBox(height: 20),

                // Start Hour Selector
                InkWell(
                  onTap: () async {
                    final picked = await showTimePicker(
                      context: context,
                      initialTime: TimeOfDay(hour: tempStart, minute: 0),
                    );
                    if (picked != null) {
                      setModalState(() => tempStart = picked.hour);
                    }
                  },
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    decoration: BoxDecoration(
                      color: VelvetColors.cardSurface(context),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: VelvetColors.border(context)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.wb_sunny_outlined, size: 20, color: VelvetColors.coralPeach),
                            const SizedBox(width: 12),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Start Active Hours', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: VelvetColors.textPrimary(context))),
                                const SizedBox(height: 2),
                                Text('Tap to choose start time', style: TextStyle(fontSize: 10, color: VelvetColors.textSecondary(context))),
                              ],
                            ),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: VelvetColors.coralPeach.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: VelvetColors.coralPeach.withValues(alpha: 0.4)),
                          ),
                          child: Text(
                            _formatHour(tempStart),
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: VelvetColors.coralPeach),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // End Hour Selector
                InkWell(
                  onTap: () async {
                    final picked = await showTimePicker(
                      context: context,
                      initialTime: TimeOfDay(hour: tempEnd, minute: 0),
                    );
                    if (picked != null) {
                      setModalState(() => tempEnd = picked.hour);
                    }
                  },
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    decoration: BoxDecoration(
                      color: VelvetColors.cardSurface(context),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: VelvetColors.border(context)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.nightlight_round, size: 20, color: VelvetColors.periwinkle),
                            const SizedBox(width: 12),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('End Active Hours', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: VelvetColors.textPrimary(context))),
                                const SizedBox(height: 2),
                                Text('Tap to choose quiet time', style: TextStyle(fontSize: 10, color: VelvetColors.textSecondary(context))),
                              ],
                            ),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: VelvetColors.periwinkle.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: VelvetColors.periwinkle.withValues(alpha: 0.4)),
                          ),
                          child: Text(
                            _formatHour(tempEnd),
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: VelvetColors.periwinkle),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                // Save button
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: VelvetColors.coralPeach,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    onPressed: () async {
                      final storage = ref.read(secureStorageProvider);
                      final prefs = ref.read(sharedPreferencesProvider);
                      await storage.setNotificationStartHour(tempStart);
                      await storage.setNotificationEndHour(tempEnd);
                      await prefs.setInt('pariyojana_notif_start_hour', tempStart);
                      await prefs.setInt('pariyojana_notif_end_hour', tempEnd);
                      setState(() {
                        _startHour = tempStart;
                        _endHour = tempEnd;
                      });
                      onRefresh?.call(() {});
                      if (context.mounted) {
                        Navigator.pop(context);
                        GlassSnackBar.show(context, '⏰ Notification schedule updated! (${_formatHour(tempStart)} – ${_formatHour(tempEnd)})');
                      }

                      // Re-arm alarms in background with the updated active hours
                      try {
                        final notifService = NotificationService();
                        final username = await storage.getUsername() ?? 'Explorer';
                        await notifService.refreshDailySchedules(
                          username: username,
                          activeProjectNames: ['Pariyojana Workspace'],
                          hasUnpublishedPapers: false,
                          hasActiveJobs: false,
                          startHour: _dailyNotifFrequency == 1 ? _exactReminderHour : tempStart,
                          endHour: tempEnd,
                          dailyFrequency: _dailyNotifFrequency,
                          exactMinute: _dailyNotifFrequency == 1 ? _exactReminderMinute : 0,
                        );
                        // Send instant confirmation notification so user knows system is armed
                        await notifService.showNotification(
                          id: 9998,
                          title: '⏰ Schedule Armed',
                          body: 'Active hours: ${_formatHour(tempStart)} – ${_formatHour(tempEnd)} ($_dailyNotifFrequency reminders/day)',
                          category: NotifCategory.system,
                        );
                      } catch (_) {}
                    },
                    child: const Text('Save Schedule ⏰', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _showExactTimePicker(BuildContext context, {StateSetter? onRefresh}) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: _exactReminderHour, minute: _exactReminderMinute),
    );
    if (picked != null) {
      final secureStorage = ref.read(secureStorageProvider);
      final prefs = ref.read(sharedPreferencesProvider);
      await secureStorage.setNotificationExactHour(picked.hour);
      await secureStorage.setNotificationExactMinute(picked.minute);
      await prefs.setInt('pariyojana_notif_exact_hour', picked.hour);
      await prefs.setInt('pariyojana_notif_exact_minute', picked.minute);
      if (mounted) {
        setState(() {
          _exactReminderHour = picked.hour;
          _exactReminderMinute = picked.minute;
        });
        onRefresh?.call(() {});
      }

      // Trigger instant schedule refresh
      try {
        final notifService = NotificationService();
        final username = await secureStorage.getUsername() ?? 'Explorer';
        await notifService.refreshDailySchedules(
          username: username,
          activeProjectNames: ['Pariyojana Workspace'],
          hasUnpublishedPapers: false,
          hasActiveJobs: false,
          startHour: picked.hour,
          endHour: _endHour,
          dailyFrequency: 1,
          exactMinute: picked.minute,
        );
      } catch (_) {}

      // Also reschedule via NotificationScheduler for guaranteed exact alarm
      await NotificationScheduler.reschedule(
        hour: picked.hour,
        minute: picked.minute,
      );

      if (mounted) {
        GlassSnackBar.show(
          this.context,
          '⏰ Reminder set for ${picked.format(this.context)}',
        );
      }
    }
  }

  String _getCurrentLanguageName(String code) {
    try {
      return kSupportedLanguages.firstWhere((l) => l.code == code).nativeName;
    } catch (_) {
      return 'English';
    }
  }

  // ── Language Flags map ─────────────────────────────────────────────────────
  static const _langFlags = <String, String>{
    'sa': '🇮🇳', 'en': '🇺🇸', 'hi': '🇮🇳', 'kn': '🇮🇳', 'bn': '🇮🇳',
    'mr': '🇮🇳', 'gu': '🇮🇳', 'ta': '🇮🇳', 'te': '🇮🇳', 'ml': '🇮🇳',
    'as': '🇮🇳', 'ks': '🇮🇳', 'haryanvi': '🇮🇳', 'bho': '🇮🇳',
    'ja': '🇯🇵', 'zh': '🇨🇳', 'zh-tw': '🇨🇳', 'fr': '🇫🇷', 'es': '🇪🇸',
    'pt': '🇵🇹', 'de': '🇩🇪', 'ru': '🇷🇺', 'ar': '🇸🇦', 'ko': '🇰🇷',
    'it': '🇮🇹', 'nl': '🇳🇱', 'tr': '🇹🇷', 'vi': '🇻🇳', 'th': '🇹🇭',
    'id': '🇮🇩', 'pl': '🇵🇱',
  };

  void _showLanguagePicker(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Consumer(
        builder: (ctx, lRef, _) {
          final currentCode = lRef.watch(languageProvider);
          return DraggableScrollableSheet(
            initialChildSize: 0.72,
            maxChildSize: 0.92,
            minChildSize: 0.45,
            builder: (_, controller) => Container(
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF000000) : Colors.white,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                border: Border(
                  top: BorderSide(
                    color: VelvetColors.coralPeach.withValues(alpha: 0.3),
                    width: 1.5,
                  ),
                ),
              ),
              child: Column(
                children: [
                  // Handle
                  const SizedBox(height: 12),
                  Container(
                    width: 44,
                    height: 4,
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white24 : Colors.black12,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Header
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [VelvetColors.coralPeach, VelvetColors.periwinkle],
                            ),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(Icons.language_rounded, color: Colors.white, size: 20),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Choose Language',
                                style: GoogleFonts.ubuntu(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: isDark ? Colors.white : const Color(0xFF0F172A),
                                ),
                              ),
                              Text(
                                '${kSupportedLanguages.length} languages • powered by Google Translate',
                                style: GoogleFonts.ubuntu(
                                  fontSize: 11,
                                  color: isDark ? Colors.white38 : Colors.black38,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Divider
                  Divider(
                    height: 1,
                    color: isDark ? Colors.white10 : Colors.black12,
                    indent: 20,
                    endIndent: 20,
                  ),
                  const SizedBox(height: 8),

                  // Language grid chips
                  Expanded(
                    child: GridView.builder(
                      controller: controller,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                        childAspectRatio: 2.8,
                      ),
                      itemCount: kSupportedLanguages.length,
                      itemBuilder: (_, i) {
                        final lang = kSupportedLanguages[i];
                        final isSelected = lang.code == currentCode;
                        final flag = _langFlags[lang.code] ??'WEB';
                        return GestureDetector(
                          onTap: () {
                            lRef.read(languageProvider.notifier).changeLanguage(lang.code);
                            Navigator.pop(ctx);
                            GlassSnackBar.show(
                              context,
                              '$flag Language set to ${lang.name}',
                            );
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? VelvetColors.coralPeach.withValues(alpha: isDark ? 0.25 : 0.12)
                                  : (isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.03)),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: isSelected
                                    ? VelvetColors.coralPeach.withValues(alpha: 0.7)
                                    : (isDark ? Colors.white12 : Colors.black12),
                                width: isSelected ? 1.5 : 1.0,
                              ),
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            child: Row(
                              children: [
                                Text(flag, style: const TextStyle(fontSize: 20)),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        lang.nativeName,
                                        style: GoogleFonts.ubuntu(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                          color: isSelected
                                              ? VelvetColors.coralPeach
                                              : (isDark ? Colors.white : const Color(0xFF1E293B)),
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      Text(
                                        lang.name,
                                        style: GoogleFonts.ubuntu(
                                          fontSize: 10,
                                          color: isSelected
                                              ? VelvetColors.coralPeach.withValues(alpha: 0.8)
                                              : (isDark ? Colors.white38 : Colors.black38),
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                                if (isSelected)
                                  const Icon(Icons.check_circle_rounded,
                                      size: 14, color: VelvetColors.coralPeach),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          );
        },
      ),
    );
  }



  Widget _buildThemeChip(WidgetRef ref, ThemeAccent accent, String label, Color color, bool isSelected) {
    return InkWell(
      onTap: () {
        ref.read(hapticServiceProvider).lightTap();
        ref.read(themeAccentProvider.notifier).setAccent(accent);
        GlassSnackBar.show(context, 'Theme Accent: $label');
      },
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? color.withValues(alpha: 0.2) : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: isSelected ? color : VelvetColors.border(context), width: isSelected ? 1.8 : 1.0),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontFamily: GoogleFonts.ubuntu().fontFamily,
                fontSize: 10.5,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                color: VelvetColors.textPrimary(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showAppLogoPicker(BuildContext context, WidgetRef ref) {
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: VelvetColors.surface(context),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (sheetContext) => Consumer(
        builder: (context, cRef, _) {
          final currentLogo = cRef.watch(appLogoProvider);
          return SizedBox(
            height: 540,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: VelvetColors.border(context),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text('Select Dynamic App Logo & Icon', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: VelvetColors.textPrimary(context))),
                const SizedBox(height: 4),
                Text('Changes both your home screen app icon and in-app branding (stealth disguises available).', style: TextStyle(fontSize: 11.5, color: VelvetColors.textSecondary(context))),
                const SizedBox(height: 18),
                Expanded(
                  child: GridView.builder(
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      childAspectRatio: 2.2,
                    ),
                    itemCount: AppLogoStyle.values.length,
                    itemBuilder: (context, index) {
                      final style = AppLogoStyle.values[index];
                      final isSelected = style == currentLogo;
                      final assetPath = AppLogoHelper.getAssetPath(style);
                      return GestureDetector(
                        onTap: () async {
                          await HapticFeedback.selectionClick();
                          await ref.read(appLogoProvider.notifier).setStyle(style);
                          if (context.mounted) {
                            Navigator.pop(context);
                            GlassSnackBar.show(
                              context,
                              'App icon switched to"${AppLogoHelper.getLogoName(style)}"!',
                            );
                          }
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          decoration: BoxDecoration(
                            color: isSelected ? VelvetColors.coralPeach.withValues(alpha: 0.15) : VelvetColors.surface(context),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isSelected ? VelvetColors.coralPeach : VelvetColors.border(context),
                              width: isSelected ? 2 : 1,
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  color: VelvetColors.coralPeach.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: assetPath != null
                                    ? Image.asset(assetPath, fit: BoxFit.cover)
                                    : Icon(AppLogoHelper.getLogoIcon(style), color: VelvetColors.iconColor(context), size: 18),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  AppLogoHelper.getLogoName(style),
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                                    color: isSelected ? VelvetColors.coralPeach : VelvetColors.textPrimary(context),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

  void _showSettingsFallbackEmailDialog(BuildContext ctx, GoogleBackupService backupService) {
    final emailController = TextEditingController();
    showDialog(
      context: ctx,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: VelvetColors.surface(ctx),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('Account Link & Cloud Sync', style: TextStyle(fontWeight: FontWeight.bold, color: VelvetColors.textPrimary(ctx))),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Link your email address to enable sovereign cloud backup and cross-device synchronization:',
              style: TextStyle(fontSize: 12, color: VelvetColors.textSecondary(ctx)),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: emailController,
              keyboardType: TextInputType.emailAddress,
              autofocus: true,
              style: TextStyle(color: VelvetColors.textPrimary(ctx)),
              decoration: InputDecoration(
                hintText: 'user@example.com',
                labelText: 'Account Email',
                prefixIcon: const Icon(Icons.email_outlined, size: 18, color: VelvetColors.coralPeach),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              emailController.dispose();
              Navigator.pop(dialogCtx);
            },
            child: Text('Cancel', style: TextStyle(color: VelvetColors.textSecondary(ctx))),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: VelvetColors.coralPeach,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () async {
              final email = emailController.text.trim();
              if (email.isNotEmpty && email.contains('@')) {
                await backupService.simulateSignIn(email);
                if (mounted) {
                  setState(() {
                    _isGoogleSignedIn = true;
                    _googleUserEmail = email;
                  });
                }
                emailController.dispose();
                if (dialogCtx.mounted) {
                  Navigator.pop(dialogCtx);
                  GlassSnackBar.show(ctx, 'Account linked as $email');
                }
              }
            },
            child: const Text('Link & Continue', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

}

Future<void> _launchExternalUrl(BuildContext context, String rawUrl) async {
  final sanitized = SecuritySanitizer.sanitizeUrl(rawUrl);
  if (!SecuritySanitizer.isValidHttpsUrl(sanitized)) {
    GlassSnackBar.show(
      context,
      'Security Block: Only secure HTTPS external links can be opened.',
      icon: Icons.security_rounded,
    );
    return;
  }
  try {
    final uri = Uri.parse(sanitized);
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (e) {
    if (context.mounted) {
      GlassSnackBar.show(
        context,
        'Could not open link: $e',
        icon: Icons.link_off_rounded,
      );
    }
  }
}

class _DeveloperInfoCard extends ConsumerWidget {
  const _DeveloperInfoCard();

  Widget _buildVersionItem(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return FutureBuilder<String>(
      future: UpdateCheckerService.currentAppVersion(),
      builder: (context, snapshot) {
        final ver = snapshot.data ?? '1.0.0';

        return Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF0C0C0E) : Colors.white,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(
              color: isDark ? Colors.white12 : const Color(0xFFE2E8F0),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.08),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top Row: 3D Frosted Jelly Folder Icon + 3-Dot Menu (UPDATE.jfif)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _build3DFrostedFolderIcon(isDark),
                  PopupMenuButton<String>(
                    icon: Icon(
                      Icons.more_vert_rounded,
                      color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                    ),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    color: isDark ? const Color(0xFF000000) : Colors.white,
                    onSelected: (val) async {
                      if (val == 'blinky') {
                        _BlinkySupporterCard.showWhatIsBlinkySheet(context);
                      } else if (val == 'privacy') {
                        await _launchExternalUrl(context, 'https://pariyojana.gt.tc/privacy.html');
                      } else if (val == 'changelog') {
                        await WhatsNewDialog.showManual(context);
                      } else if (val == 'github') {
                        await _launchExternalUrl(context, 'https://github.com/Naveen-21-Cyber/Pariyojana-Mobile-App-/releases');
                      } else if (val == 'check') {
                        GlassSnackBar.show(context, 'Checking Play Store for updates… ');
                        final playNotifier = ref.read(playInlineInstallProvider.notifier);
                        await playNotifier.checkForUpdate();
                        final playState = ref.read(playInlineInstallProvider);
                        if (!context.mounted) return;
                        if (playState.status == PlayInstallStatus.available) {
                          await playNotifier.startFlexibleUpdate();
                        } else if (playState.status == PlayInstallStatus.upToDate) {
                          GlassSnackBar.show(context, 'Pariyojana is fully up to date!');
                        } else {
                          // App not on Play Store (sideloaded / dev build) — no GitHub fallback.
                          if (context.mounted) {
                            GlassSnackBar.show(
                              context,
                              'App not installed via Play Store — updates delivered via APK release.',
                            );
                          }
                        }
                      }
                    },
                    itemBuilder: (ctx) => [
                      const PopupMenuItem(
                        value: 'blinky',
                        child: Row(
                          children: [
                            ProfessionalIcon('•', size: 16),
                            SizedBox(width: 10),
                            Text('Who is Blinky?'),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'check',
                        child: Row(
                          children: [
                            Icon(Icons.sync_rounded, size: 18, color: VelvetColors.coralPeach),
                            SizedBox(width: 10),
                            Text('Check for Updates'),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'changelog',
                        child: Row(
                          children: [
                            Icon(Icons.auto_awesome_rounded, size: 18, color: VelvetColors.periwinkle),
                            SizedBox(width: 10),
                            Text("View What's New"),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'privacy',
                        child: Row(
                          children: [
                            Icon(Icons.shield_outlined, size: 18, color: VelvetColors.mint),
                            SizedBox(width: 10),
                            Text('Privacy Policy'),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'github',
                        child: Row(
                          children: [
                            Icon(Icons.code_rounded, size: 18, color: VelvetColors.mint),
                            SizedBox(width: 10),
                            Text('GitHub Releases'),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),

              const SizedBox(height: 14),

              // Subheader badge: NEW • PRODUCTION BUILD
              Row(
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: Color(0xFF10B981),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'PRODUCTION • OFFICIAL BUILD',
                    style: GoogleFonts.ubuntu(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.0,
                      color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 6),

              // Title: Pariyojana Sovereign Core + Version Chip
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Pariyojana Sovereign Core',
                      style: GoogleFonts.ubuntu(
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                        color: isDark ? Colors.white : const Color(0xFF0F172A),
                        letterSpacing: -0.4,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: VelvetColors.coralPeach.withValues(alpha: isDark ? 0.2 : 0.12),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: VelvetColors.coralPeach.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Text(
                      'v$ver',
                      style: GoogleFonts.ubuntuMono(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: VelvetColors.coralPeach,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 14),

              // 4 Metric Badges Row
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _buildUpdatePill('120 FPS', const Color(0xFFF59E0B), isDark),
                  _buildUpdatePill('Encrypted', const Color(0xFF10B981), isDark),
                  _buildUpdatePill('4 Workspaces', const Color(0xFF6366F1), isDark),
                  _buildUpdatePill('Private', const Color(0xFFEC4899), isDark),
                ],
              ),

              const SizedBox(height: 18),

              // Action Buttons Row
              Row(
                children: [
                  Expanded(
                    child: Consumer(
                      builder: (ctx, ref, _) {
                        final playState = ref.watch(playInlineInstallProvider);
                        final isDownloading = playState.status == PlayInstallStatus.downloading;
                        final isInstalling = playState.status == PlayInstallStatus.installing;
                        final isWorking = isDownloading || isInstalling || playState.status == PlayInstallStatus.checking;
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: VelvetColors.coralPeach,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                elevation: 2,
                              ),
                              icon: isWorking
                                  ? const SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                    )
                                  : const Icon(Icons.system_update_rounded, size: 16),
                              label: Text(
                                isDownloading
                                    ? 'Downloading ${playState.downloadProgress}%'
                                    : isInstalling
                                        ? 'Installing…'
                                        : 'Check for Updates',
                                style: GoogleFonts.ubuntu(fontWeight: FontWeight.bold, fontSize: 12.5),
                              ),
                              onPressed: isWorking
                                  ? null
                                  : () async {
                                      unawaited(ref.read(hapticServiceProvider).mediumImpact());
                                      final playNotifier = ref.read(playInlineInstallProvider.notifier);
                                      final currentPlayState = ref.read(playInlineInstallProvider);

                                      // If Play already downloaded an update, complete it.
                                      if (currentPlayState.status == PlayInstallStatus.pending) {
                                        await playNotifier.completeFlexibleUpdate();
                                        return;
                                      }

                                      // Try Play Store inline update first.
                                      GlassSnackBar.show(context, 'Checking Play Store for updates… ');
                                      await playNotifier.checkForUpdate();
                                      final newPlayState = ref.read(playInlineInstallProvider);

                                      if (newPlayState.status == PlayInstallStatus.available) {
                                        // Triggers Google Play’s native half-sheet update UI.
                                        await playNotifier.startFlexibleUpdate();
                                        return;
                                      }

                                      if (newPlayState.status == PlayInstallStatus.upToDate) {
                                        if (context.mounted) GlassSnackBar.show(context, 'Pariyojana is fully up to date! (v$ver)');
                                        return;
                                      }

                                      // Not on Play Store (sideloaded / dev build) — no GitHub fallback.
                                      if (context.mounted) {
                                        GlassSnackBar.show(
                                          context,
                                          'App not installed via Play Store — updates delivered via APK release.',
                                        );
                                      }
                                    },
                            ),
                            // Download progress bar
                            if (isDownloading) ...[
                              const SizedBox(height: 6),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(4),
                                child: LinearProgressIndicator(
                                  value: playState.downloadProgress / 100.0,
                                  backgroundColor: VelvetColors.coralPeach.withValues(alpha: 0.2),
                                  color: VelvetColors.coralPeach,
                                  minHeight: 4,
                                ),
                              ),
                            ],
                          ],
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  InkWell(
                    onTap: () {
                      ref.read(hapticServiceProvider).lightTap();
                      WhatsNewDialog.showManual(context);
                    },
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF0C0C0E) : const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isDark ? Colors.white12 : const Color(0xFFE2E8F0),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.auto_awesome_rounded, size: 16, color: VelvetColors.periwinkle),
                          const SizedBox(width: 6),
                          Text(
                            "What's New",
                            style: GoogleFonts.ubuntu(
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                              color: isDark ? Colors.white : const Color(0xFF1E293B),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _build3DFrostedFolderIcon(bool isDark) {
    return Container(
      width: 58,
      height: 58,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFFFF9E66),
            Color(0xFFFF6347),
            Color(0xFF8B5CF6),
            Color(0xFF6366F1),
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFFF6347).withValues(alpha: 0.4),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            top: 2,
            left: 6,
            right: 6,
            child: Container(
              height: 18,
              decoration: BoxDecoration(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.white.withValues(alpha: 0.5),
                    Colors.white.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),
          const Icon(
            Icons.folder_copy_rounded,
            color: Colors.white,
            size: 28,
          ),
        ],
      ),
    );
  }

  Widget _buildUpdatePill(String label, Color color, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: isDark ? 0.15 : 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: isDark ? 0.4 : 0.25)),
      ),
      child: Text(
        label,
        style: GoogleFonts.ubuntu(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: isDark ? color.withValues(alpha: 0.95) : color.withValues(alpha: 0.85),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      children: [
        // 1st: Version Info
        _buildVersionItem(context, ref),
        const SizedBox(height: 16),
        // 2nd: PARIYOJANA OS Blueprint Header
        const PariyojanaBlueprintHeader(height: 120, authorTag: 'PARIYOJANA OS'),
        const SizedBox(height: 16),
        // 3rd: Polished Formal Executive Developer Profile Card
        const _ExecutiveDeveloperProfileCard(),
        const SizedBox(height: 16),
        // 4th: Standalone Open-Source Growth Badge
        const Center(
          child: HelpPariyojanaGrowBadge(
            targetUrl: 'https://pariyojana.gt.tc/',
            text: 'Visit Official Pariyojana Website',
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }
}

// ignore_for_file: unused_import
class _BlinkySupporterCard extends StatefulWidget {
  const _BlinkySupporterCard();

  static void showWhatIsBlinkySheet(BuildContext context, [Color? glowColor]) {
    final effectiveGlow = glowColor ?? const Color(0xFF8B5CF6);
    _BlinkySupporterCardState._showWhatIsBlinkySheetStatic(context, effectiveGlow);
  }

  @override
  State<_BlinkySupporterCard> createState() => _BlinkySupporterCardState();
}

// ── Blinky mood definition ─────────────────────────────────────────────────────
enum _BlinkyMood {
  happy,
  excited,
  sleepy,
  focused,
  proud,
}

class _BlinkySupporterCardState extends State<_BlinkySupporterCard>
    with TickerProviderStateMixin {
  // ── Mood state ────────────────────────────────────────────────────────────
  _BlinkyMood _mood = _BlinkyMood.happy;
  int _quoteIndex = 0;

  // ── Streak ────────────────────────────────────────────────────────────────
  int _cheerCount = 0;
  static const _kBlinkyCheerKey = 'blinky_cheer_count';
  static const _kBlinkyCheerDateKey = 'blinky_cheer_date';

  // ── Animations ────────────────────────────────────────────────────────────
  late AnimationController _floatCtrl;
  late AnimationController _pulseCtrl;
  late AnimationController _wiggleCtrl;
  late Animation<double> _floatAnim;
  late Animation<double> _pulseAnim;
  late Animation<double> _wiggleAnim;

  Timer? _idleTimer;
  bool _isPulsing = false;

  // ── Mood data ─────────────────────────────────────────────────────────────
  static const _moodMeta = <_BlinkyMood, Map<String, dynamic>>{
    _BlinkyMood.happy: {
      'label': 'Happy',
      'glow': Color(0xFFA855F7),
      'bg': Color(0xFF19122B),
      'bgLight': Color(0xFFFAF5FF),
      'quotes': [
        "I'm Blinky! Your mindful companion keeping you energized & burnout-free!",
        'Take mindful micro-breaks with me so you code & study at peak focus!',
        "Take a deep breath — you're doing amazing!",
        'Blinky believes you can debug ANYTHING! →',
        'Your creativity is your superpower, unleash it!',
      ],
    },
    _BlinkyMood.excited: {
      'label': 'Excited',
      'glow': Color(0xFFF59E0B),
      'bg': Color(0xFF1A1408),
      'bgLight': Color(0xFFFFFBEB),
      'quotes': [
        "OH WOW! You're literally building the future right now!",
        'BLINKY IS SO PROUD OF YOUR PROGRESS!!',
        "Need a boost? Tap'Who is Blinky'below to see my superpowers!",
        "You've got this! Blinky has ZERO doubts about you!",
        "LEGENDARY ENGINEER DETECTED. That's you.",
      ],
    },
    _BlinkyMood.sleepy: {
      'label': 'Sleepy',
      'glow': Color(0xFF6366F1),
      'bg': Color(0xFF0E0E1A),
      'bgLight': Color(0xFFF0F0FF),
      'quotes': [
        'Rest your eyes for 20 seconds. Blinky will wait...',
        "Even Blinky needs a nap sometimes. It's okay.",
        'Great code is written by rested minds. Sleep is productive.',
        'Take a 5-minute walk. The bug will still be there.',
        'Hydrate. Breathe. Then come back and conquer.',
      ],
    },
    _BlinkyMood.focused: {
      'label': 'Focused',
      'glow': Color(0xFF10B981),
      'bg': Color(0xFF071511),
      'bgLight': Color(0xFFECFDF5),
      'quotes': [
        'Deep work mode activated. You are unstoppable.',
        'Zero distractions. Just you, the keyboard, and the vision. ⌨',
        'Blinky is silently cheering from the corner.',
        'One feature at a time. One commit at a time. Ship it.',
        'The flow state is real, and you are IN IT. Keep going!',
      ],
    },
    _BlinkyMood.proud: {
      'label': 'Proud',
      'glow': Color(0xFFEC4899),
      'bg': Color(0xFF1A0A12),
      'bgLight': Color(0xFFFFF0F6),
      'quotes': [
        "Blinky can't stop bragging about you to other mascots.",
        'Look how far you have come. Seriously. LOOK.',
        'Every feature you ship makes the world slightly better.',
        'Your commit history is a love letter to the future.',
        'Pariyojana exists because of YOU. Never forget that.',
      ],
    },
  };

  @override
  void initState() {
    super.initState();

    // Float animation — gentle vertical bob
    _floatCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat(reverse: true);
    _floatAnim = Tween<double>(begin: -5.0, end: 5.0).animate(
      CurvedAnimation(parent: _floatCtrl, curve: Curves.easeInOut),
    );

    // Pulse animation — scale burst on tap
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
    );
    _pulseAnim = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.28), weight: 50),
      TweenSequenceItem(tween: Tween(begin: 1.28, end: 1.0), weight: 50),
    ]).animate(CurvedAnimation(parent: _pulseCtrl, curve: Curves.easeInOut));
    _pulseCtrl.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        if (mounted) setState(() => _isPulsing = false);
      }
    });

    // Wiggle animation — side-to-side on idle
    _wiggleCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _wiggleAnim = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: -0.08), weight: 25),
      TweenSequenceItem(tween: Tween(begin: -0.08, end: 0.08), weight: 50),
      TweenSequenceItem(tween: Tween(begin: 0.08, end: 0.0), weight: 25),
    ]).animate(CurvedAnimation(parent: _wiggleCtrl, curve: Curves.easeInOut));

    _loadCheerCount();
    _scheduleWiggle();
  }

  @override
  void dispose() {
    _floatCtrl.dispose();
    _pulseCtrl.dispose();
    _wiggleCtrl.dispose();
    _idleTimer?.cancel();
    super.dispose();
  }

  void _scheduleWiggle() {
    _idleTimer?.cancel();
    _idleTimer = Timer(const Duration(seconds: 4), () {
      if (mounted && !_isPulsing) {
        _wiggleCtrl.forward(from: 0).then((_) => _scheduleWiggle());
      } else {
        _scheduleWiggle();
      }
    });
  }

  Future<void> _loadCheerCount() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final today = DateTime.now().toIso8601String().substring(0, 10);
      final savedDate = prefs.getString(_kBlinkyCheerDateKey) ?? '';
      if (savedDate != today) {
        // New day — reset
        await prefs.setInt(_kBlinkyCheerKey, 0);
        await prefs.setString(_kBlinkyCheerDateKey, today);
      }
      if (mounted) {
        setState(() => _cheerCount = prefs.getInt(_kBlinkyCheerKey) ?? 0);
      }
    } catch (_) {}
  }

  Future<void> _incrementCheer() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final today = DateTime.now().toIso8601String().substring(0, 10);
      await prefs.setString(_kBlinkyCheerDateKey, today);
      final next = (_cheerCount + 1);
      await prefs.setInt(_kBlinkyCheerKey, next);
      if (mounted) setState(() => _cheerCount = next);
    } catch (_) {}
  }

  void _onBlinkyTap() {
    if (_isPulsing) return;
    _isPulsing = true;
    _pulseCtrl.forward(from: 0);
    _idleTimer?.cancel();
    _scheduleWiggle();
    final quotes = (_moodMeta[_mood]!['quotes'] as List<String>);
    setState(() {
      _quoteIndex = (_quoteIndex + 1) % quotes.length;
    });
    _incrementCheer();
  }

  void _cycleMood() {
    const moods = _BlinkyMood.values;
    final next = moods[(moods.indexOf(_mood) + 1) % moods.length];
    setState(() {
      _mood = next;
      _quoteIndex = 0;
    });
    _onBlinkyTap();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final meta = _moodMeta[_mood]!;
    final glowColor = meta['glow'] as Color;
    final bgColor = isDark ? meta['bg'] as Color : meta['bgLight'] as Color;
    final quotes = meta['quotes'] as List<String>;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: glowColor.withValues(alpha: isDark ? 0.45 : 0.3),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: glowColor.withValues(alpha: isDark ? 0.25 : 0.12),
            blurRadius: 24,
            spreadRadius: 0,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          // Top Header Row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: glowColor.withValues(alpha: 0.2),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.favorite_rounded, color: glowColor, size: 14),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'Blinky Supporter',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.ubuntu(
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                          color: isDark ? Colors.white : const Color(0xFF1C1714),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    GestureDetector(
                      onTap: () => _showWhatIsBlinkySheet(context, glowColor),
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: glowColor.withValues(alpha: 0.15),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.info_outline_rounded,
                          size: 13,
                          color: glowColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: glowColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: glowColor.withValues(alpha: 0.35)),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'Cheered $_cheerCount× today',
                      style: GoogleFonts.ubuntu(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: glowColor,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // 2-Column Body: Left = Mood & Quotes, Right = 3D Fluffy Blinky Character
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Left Column: Mood Selection + Quotes ────────────────────────
              Expanded(
                flex: 11,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Mood Section Label
                    Text(
                      'SELECT MOOD',
                      style: GoogleFonts.ubuntu(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                        color: glowColor.withValues(alpha: 0.9),
                      ),
                    ),
                    const SizedBox(height: 6),
                    // Mood Pills (Horizontal / Wrap)
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: _BlinkyMood.values.map((m) {
                        final isSelected = m == _mood;
                        final mMeta = _moodMeta[m]!;
                        final mLabel = mMeta['label'] as String;
                        final mGlow = mMeta['glow'] as Color;

                        return GestureDetector(
                          onTap: () {
                            setState(() {
                              _mood = m;
                              _quoteIndex = 0;
                            });
                            _onBlinkyTap();
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? mGlow.withValues(alpha: isDark ? 0.35 : 0.25)
                                  : (isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.04)),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: isSelected
                                    ? mGlow
                                    : (isDark ? Colors.white12 : Colors.black12),
                                width: isSelected ? 1.5 : 1,
                              ),
                            ),
                            child: Text(
                              mLabel,
                              style: GoogleFonts.ubuntu(
                                fontSize: 10,
                                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                                color: isSelected
                                    ? (isDark ? Colors.white : mGlow)
                                    : (isDark ? Colors.white60 : Colors.black54),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),

                    const SizedBox(height: 10),

                    // Quote Speech Bubble
                    Text(
                      'DAILY CHEER',
                      style: GoogleFonts.ubuntu(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                        color: glowColor.withValues(alpha: 0.9),
                      ),
                    ),
                    const SizedBox(height: 4),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 350),
                      transitionBuilder: (child, anim) => FadeTransition(
                        opacity: anim,
                        child: SlideTransition(
                          position: Tween<Offset>(begin: const Offset(0, 0.1), end: Offset.zero).animate(anim),
                          child: child,
                        ),
                      ),
                      child: Container(
                        key: ValueKey('$_mood-$_quoteIndex'),
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                        decoration: BoxDecoration(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.06)
                              : glowColor.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: glowColor.withValues(alpha: isDark ? 0.3 : 0.2),
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(Icons.format_quote_rounded, size: 14, color: glowColor),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                quotes[_quoteIndex % quotes.length],
                                style: GoogleFonts.ubuntu(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: isDark ? const Color(0xFFE9D5FF) : const Color(0xFF3B0764),
                                  height: 1.4,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 12),

              // ── Right Column: 3D Fluffy Blinky Character ─────────────────────
              Expanded(
                flex: 8,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // 1. Tappable 3D Fluffy Mascot
                    GestureDetector(
                      onTap: _onBlinkyTap,
                      onLongPress: _cycleMood,
                      behavior: HitTestBehavior.opaque,
                      child: AnimatedBuilder(
                        animation: Listenable.merge([_floatCtrl, _pulseCtrl, _wiggleCtrl]),
                        builder: (ctx, child) {
                          return Transform.translate(
                            offset: Offset(0, _floatAnim.value),
                            child: Transform.rotate(
                              angle: _wiggleAnim.value,
                              child: Transform.scale(
                                scale: _pulseAnim.value,
                                child: child,
                              ),
                            ),
                          );
                        },
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            // Glowing Halo / Pedestal
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 400),
                              width: 108,
                              height: 108,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: glowColor.withValues(alpha: 0.4),
                                    blurRadius: 28,
                                    spreadRadius: 4,
                                  ),
                                ],
                              ),
                            ),
                            // 3D Fluffy Blinky Mascot
                            Container(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: glowColor.withValues(alpha: 0.6),
                                  width: 2.5,
                                ),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(60),
                                child: Image.asset(
                                  'assets/branding/BlinkyOrg.png',
                                  width: 100,
                                  height: 100,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => Container(
                                    width: 100,
                                    height: 100,
                                    decoration: BoxDecoration(
                                      color: glowColor.withValues(alpha: 0.2),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Center(
                                      child: ProfessionalIcon('•', size: 48),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),

                    // 2."Tap Blinky!"badge (tappable to cheer & wiggle)
                    GestureDetector(
                      onTap: _onBlinkyTap,
                      behavior: HitTestBehavior.opaque,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: glowColor.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: glowColor.withValues(alpha: 0.35)),
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.touch_app_rounded, size: 12, color: glowColor),
                              const SizedBox(width: 4),
                              Text(
                                'Tap Blinky!',
                                style: GoogleFonts.ubuntu(
                                  fontSize: 10,
                                  color: glowColor,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),

                    // 3."Who is Blinky?"button directly down from"Tap Blinky!"
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () => _showWhatIsBlinkySheet(context, glowColor),
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: glowColor.withValues(alpha: isDark ? 0.28 : 0.16),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: glowColor.withValues(alpha: isDark ? 0.65 : 0.45),
                              width: 1.3,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: glowColor.withValues(alpha: isDark ? 0.25 : 0.10),
                                blurRadius: 6,
                                offset: const Offset(0, 1),
                              ),
                            ],
                          ),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.help_outline_rounded, size: 12, color: glowColor),
                                const SizedBox(width: 4),
                                Text(
                                  'Who is Blinky?',
                                  style: GoogleFonts.ubuntu(
                                    fontSize: 9.5,
                                    color: isDark ? Colors.white : const Color(0xFF3B0764),
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // ── "Who is Blinky & Why is he used?" Bottom Action Strip ─────────
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => _showWhatIsBlinkySheet(context, glowColor),
              borderRadius: BorderRadius.circular(16),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: glowColor.withValues(alpha: isDark ? 0.20 : 0.12),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: glowColor.withValues(alpha: isDark ? 0.50 : 0.35),
                    width: 1.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: glowColor.withValues(alpha: isDark ? 0.25 : 0.10),
                      blurRadius: 10,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: glowColor.withValues(alpha: 0.25),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.psychology_alt_rounded, size: 16, color: glowColor),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Who is Blinky & Why is he used?',
                            style: GoogleFonts.ubuntu(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: isDark ? Colors.white : const Color(0xFF3B0764),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Tap to explore purpose, focus modes & burnout prevention',
                            style: GoogleFonts.ubuntu(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w500,
                              color: isDark ? const Color(0xFFCBD5E1) : const Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.arrow_forward_ios_rounded, size: 12, color: glowColor),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showWhatIsBlinkySheet(BuildContext context, Color glowColor) {
    _showWhatIsBlinkySheetStatic(context, glowColor);
  }

  static void _showWhatIsBlinkySheetStatic(BuildContext context, Color glowColor) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.88,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 20),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF161226) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
            border: Border.all(
              color: glowColor.withValues(alpha: isDark ? 0.4 : 0.3),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: glowColor.withValues(alpha: isDark ? 0.35 : 0.15),
                blurRadius: 32,
                spreadRadius: 2,
              ),
            ],
          ),
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 4,
                    decoration: BoxDecoration(
                      color: (isDark ? Colors.white30 : Colors.black26),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: glowColor, width: 2),
                        boxShadow: [
                          BoxShadow(
                            color: glowColor.withValues(alpha: 0.35),
                            blurRadius: 14,
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(30),
                        child: Image.asset(
                          'assets/branding/BlinkyOrg.png',
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Container(
                            color: glowColor.withValues(alpha: 0.2),
                            child: const Center(
                              child: ProfessionalIcon('•', size: 28),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Who is Blinky?',
                            style: GoogleFonts.ubuntu(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              color: isDark ? Colors.white : const Color(0xFF1E1B4B),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Pariyojana Official Morale & Focus Companion',
                            style: GoogleFonts.ubuntu(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: glowColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: Icon(
                        Icons.close_rounded,
                        size: 20,
                        color: isDark ? Colors.white70 : Colors.black54,
                      ),
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: glowColor.withValues(alpha: isDark ? 0.12 : 0.07),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: glowColor.withValues(alpha: isDark ? 0.25 : 0.18),
                    ),
                  ),
                  child: Text(
                    'Blinky is Pariyojana\'s resident mindful mascot — designed to keep solo builders, engineers, and researchers calm, energized, and mentally resilient during intense development marathons.',
                    style: GoogleFonts.ubuntu(
                      fontSize: 12.5,
                      height: 1.5,
                      fontWeight: FontWeight.w500,
                      color: isDark ? const Color(0xFFE2E8F0) : const Color(0xFF334155),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'WHO IS BLINKY & WHY IS HE USED?',
                  style: GoogleFonts.ubuntu(
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.1,
                    color: glowColor,
                  ),
                ),
                const SizedBox(height: 10),
                _buildBlinkyWhyRow(
                  isDark,
                  glowColor,
                  'Mindful Reset & Burnout Prevention',
                  'Deep engineering sessions cause cognitive fatigue. Tapping Blinky delivers restorative quotes and focus reminders to maintain high mental stamina.',
                ),
                const SizedBox(height: 8),
                _buildBlinkyWhyRow(
                  isDark,
                  glowColor,
                  'Dynamic Mood Frequencies',
                  'Switch between Happy, Excited, Sleepy, Focused, and Proud states to tune your workspace energy to your current task intensity.',
                ),
                const SizedBox(height: 8),
                _buildBlinkyWhyRow(
                  isDark,
                  glowColor,
                  'Cheer Streak & Micro-Breaks',
                  'Tracks your daily cheer interactions (Cheered N× today), celebrating consistency and rewarding positive work momentum.',
                ),
                const SizedBox(height: 8),
                _buildBlinkyWhyRow(
                  isDark,
                  glowColor,
                  'Tactile Physical Stress Relief',
                  'Interactive physics with 3D floating, nodding, and wiggling animations offer quick, satisfying tactile pauses between commits.',
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: glowColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      elevation: 0,
                    ),
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: Text(
                      'Keep Shining, Blinky!',
                      style: GoogleFonts.ubuntu(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static Widget _buildBlinkyWhyRow(
    bool isDark,
    Color glowColor,
    String title,
    String description,
  ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: glowColor,
              shape: BoxShape.circle,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: GoogleFonts.ubuntu(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: isDark ? Colors.white : const Color(0xFF1E293B),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                description,
                style: GoogleFonts.ubuntu(
                  fontSize: 11,
                  height: 1.4,
                  fontWeight: FontWeight.w500,
                  color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}


class _ExecutiveDeveloperProfileCard extends ConsumerWidget {
  const _ExecutiveDeveloperProfileCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      decoration: BoxDecoration(
        color: VelvetColors.cardSurface(context),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: isDark ? Colors.white12 : const Color(0xFFE2E8F0),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.08),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: Column(
          children: [
            // 1. Serene Sky & Fluffy Cloud Banner with Follow + Button
            SizedBox(
              height: 120,
              width: double.infinity,
              child: Stack(
                children: [
                  // Sky Gradient
                  Positioned.fill(
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: isDark
                              ? const [Color(0xFF1E3A8A), Color(0xFF1E293B)]
                              : const [Color(0xFFA5C8F8), Color(0xFFD6E6FB), Color(0xFFF1F5F9)],
                        ),
                      ),
                    ),
                  ),
                  // Stylized Clouds
                  Positioned(
                    top: 20,
                    left: 20,
                    child: Container(
                      width: 90,
                      height: 38,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: isDark ? 0.08 : 0.45),
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 35,
                    left: 60,
                    child: Container(
                      width: 120,
                      height: 48,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: isDark ? 0.12 : 0.6),
                        borderRadius: BorderRadius.circular(24),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 15,
                    right: 90,
                    child: Container(
                      width: 80,
                      height: 40,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: isDark ? 0.10 : 0.5),
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                  ),
                  // Top Right: Follow + Button (dev_profile.jfif)
                  Positioned(
                    top: 14,
                    right: 14,
                    child: GestureDetector(
                      onTap: () {
                        ref.read(hapticServiceProvider).lightTap();
                        _launchExternalUrl(context, 'https://github.com/Naveen-21-Cyber');
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF000000) : Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: isDark ? Colors.white24 : const Color(0xFFE2E8F0)),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.12),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Follow',
                              style: GoogleFonts.ubuntu(
                                fontSize: 12,
                                fontWeight: FontWeight.w900,
                                color: isDark ? Colors.white : const Color(0xFF111827),
                              ),
                            ),
                            const SizedBox(width: 4),
                            Icon(Icons.add_rounded, size: 14, color: isDark ? Colors.white : const Color(0xFF111827)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // 2. Avatar with Rainbow Spectrum Ring (Centered, overlapping banner)
            Transform.translate(
              offset: const Offset(0, -40),
              child: Column(
                children: [
                  Container(
                    width: 78,
                    height: 78,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: SweepGradient(
                        colors: [
                          Color(0xFF9333EA), // Purple
                          Color(0xFF3B82F6), // Blue
                          Color(0xFF06B6D4), // Cyan
                          Color(0xFF10B981), // Green
                          Color(0xFFFBBF24), // Yellow
                          Color(0xFFF97316), // Orange
                          Color(0xFFEF4444), // Red
                          Color(0xFF9333EA), // Loop
                        ],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Color(0x559333EA),
                          blurRadius: 14,
                          offset: Offset(0, 4),
                        ),
                      ],
                    ),
                    padding: const EdgeInsets.all(3.2),
                    child: Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isDark ? const Color(0xFF000000) : Colors.white,
                      ),
                      padding: const EdgeInsets.all(2.5),
                      child: ClipOval(
                        child: Container(
                          color: isDark ? const Color(0xFF111114) : const Color(0xFFF1F5F9),
                          child: const Center(
                            child: Text(
                              'NT',
                              style: TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 24,
                                color: Color(0xFF6366F1),
                                letterSpacing: -0.5,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),

                  // 3. Experience Meter: exp. |||||||||||||||||
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'exp.',
                        style: GoogleFonts.ubuntu(
                          fontSize: 10.5,
                          fontWeight: FontWeight.bold,
                          color: VelvetColors.textSecondary(context),
                        ),
                      ),
                      const SizedBox(width: 6),
                      ...List.generate(18, (idx) {
                        const colors = [
                          Color(0xFF9333EA), Color(0xFF7C3AED), Color(0xFF6366F1), Color(0xFF3B82F6),
                          Color(0xFF0EA5E9), Color(0xFF06B6D4), Color(0xFF14B8A6), Color(0xFF10B981),
                          Color(0xFF22C55E), Color(0xFF84CC16), Color(0xFFEAB308), Color(0xFFF59E0B),
                          Color(0xFFF97316), Color(0xFFEF4444),
                          Color(0xFF94A3B8), Color(0xFF94A3B8), Color(0xFFCBD5E1), Color(0xFFCBD5E1),
                        ];
                        final c = colors[idx % colors.length];
                        return Container(
                          width: 3,
                          height: 11,
                          margin: const EdgeInsets.symmetric(horizontal: 1.2),
                          decoration: BoxDecoration(
                            color: isDark && idx >= 14 ? Colors.white24 : c,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        );
                      }),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // 4. Name, App Developer Badge & Title
                  Text(
                    'Naveen Telasang',
                    style: GoogleFonts.ubuntu(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: VelvetColors.textPrimary(context),
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)],
                      ),
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF6366F1).withValues(alpha: 0.35),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.verified_user_rounded, size: 12, color: Colors.white),
                        const SizedBox(width: 5),
                        Text(
                          'APP DEVELOPER & ARCHITECT',
                          style: GoogleFonts.ubuntu(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Text(
                      'App Developer • Cyber Security Analyst • Pentester\nMobile Systems Architect & Sovereign Software Engineer',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.ubuntu(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: VelvetColors.textSecondary(context),
                        height: 1.35,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // 5. 3-Column Floating Stat Card (Secure | Telemetry | Sovereign)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF161E2E) : const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: isDark ? Colors.white12 : const Color(0xFFE2E8F0),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(child: _buildDevStat(context, '100%', 'Secure')),
                          Container(width: 1, height: 28, color: isDark ? Colors.white12 : const Color(0xFFE2E8F0)),
                          Expanded(child: _buildDevStat(context, 'Zero', 'Tracking')),
                          Container(width: 1, height: 28, color: isDark ? Colors.white12 : const Color(0xFFE2E8F0)),
                          Expanded(child: _buildDevStat(context, '100%', 'Sovereign')),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),

                  // 6. Minimal Social Links Row (Cyber_Buddy | X | GitHub)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _buildDevSocialBtn(
                          context,
                          icon: Icons.shield_outlined,
                          tooltip: 'Cyber_Buddy Official Hub',
                          onTap: () => _launchExternalUrl(context, 'https://cyberbuddy.gt.tc/'),
                        ),
                        _buildDevSocialBtn(
                          context,
                          icon: Icons.alternate_email_rounded,
                          tooltip: 'Portfolio & Research',
                          onTap: () => _launchExternalUrl(context, 'https://pariyojana.gt.tc/'),
                        ),
                        _buildDevSocialBtn(
                          context,
                          icon: Icons.code_rounded,
                          tooltip: 'GitHub @Naveen-21-Cyber',
                          onTap: () => _launchExternalUrl(context, 'https://github.com/Naveen-21-Cyber'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDevStat(BuildContext context, String value, String label) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          style: GoogleFonts.ubuntu(
            fontSize: 15,
            fontWeight: FontWeight.w900,
            color: VelvetColors.textPrimary(context),
            letterSpacing: -0.2,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: GoogleFonts.ubuntu(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: VelvetColors.textSecondary(context),
          ),
        ),
      ],
    );
  }

  Widget _buildDevSocialBtn(
    BuildContext context, {
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF111114) : const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isDark ? Colors.white12 : const Color(0xFFE2E8F0),
              ),
            ),
            child: Icon(
              icon,
              size: 18,
              color: isDark ? Colors.white70 : const Color(0xFF475569),
            ),
          ),
        ),
      ),
    );
  }
}

class _VadyaMusicPlayerDeck extends ConsumerStatefulWidget {
  const _VadyaMusicPlayerDeck();

  @override
  ConsumerState<_VadyaMusicPlayerDeck> createState() => _VadyaMusicPlayerDeckState();
}

// ── Vinyl disc CustomPainter (Realistic Spinning Grooves & Specular Sheen) ───
class _VinylPainter extends CustomPainter {
  final double rotation; // in radians
  const _VinylPainter(this.rotation);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(rotation);
    canvas.translate(-center.dx, -center.dy);

    // Outer disc (deep obsidian vinyl)
    canvas.drawCircle(center, radius, Paint()..color = const Color(0xFF141414));

    // Stroboscopic rim markers (clearly reveal rotation)
    final rimPaint = Paint()..color = Colors.white.withValues(alpha: 0.28);
    for (int i = 0; i < 24; i++) {
      final a = (i * 2 * pi) / 24;
      final p = Offset(center.dx + (radius - 2.5) * cos(a), center.dy + (radius - 2.5) * sin(a));
      canvas.drawCircle(p, 1.2, rimPaint);
    }

    // Concentric micro-grooves
    for (int i = 1; i <= 8; i++) {
      final r = radius * (0.35 + i * 0.076);
      if (r >= radius - 4) break;
      canvas.drawCircle(
        center,
        r,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.06)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8,
      );
    }

    // Anisotropic light sheen wedges (bowtie specular reflections that rotate with vinyl)
    final sheenPaint = Paint()
      ..shader = SweepGradient(
        colors: [
          Colors.transparent,
          Colors.white.withValues(alpha: 0.18),
          Colors.transparent,
          Colors.white.withValues(alpha: 0.18),
          Colors.transparent,
        ],
        stops: const [0.0, 0.25, 0.5, 0.75, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius * 0.94, sheenPaint);

    // Label circle (coral-red)
    canvas.drawCircle(center, radius * 0.35, Paint()..color = const Color(0xFFE8503A));

    // Label inner decorative ring
    canvas.drawCircle(
      center,
      radius * 0.28,
      Paint()
        ..color = const Color(0xFFC03A26)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );

    // Revolving label marker dot and radial index notches
    final markerPos = Offset(center.dx + (radius * 0.22), center.dy);
    canvas.drawCircle(markerPos, 3.2, Paint()..color = Colors.white);
    final notchPaint = Paint()
      ..color = Colors.white70
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;
    canvas.drawLine(
      Offset(center.dx - radius * 0.32, center.dy),
      Offset(center.dx - radius * 0.20, center.dy),
      notchPaint,
    );

    // Spindle hole
    canvas.drawCircle(center, radius * 0.06, Paint()..color = const Color(0xFF111111));
    canvas.drawCircle(center, radius * 0.025, Paint()..color = Colors.white70);

    canvas.restore();
  }

  @override
  bool shouldRepaint(_VinylPainter old) => old.rotation != rotation;
}

class _VadyaMusicPlayerDeckState extends ConsumerState<_VadyaMusicPlayerDeck>
    with TickerProviderStateMixin {
  late AnimationController _vinylCtrl; // vinyl spin

  @override
  void initState() {
    super.initState();
    _vinylCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    );
  }

  @override
  void dispose() {
    _vinylCtrl.dispose();
    super.dispose();
  }

  void _showTrackPickerSheet(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sound = ref.read(soundServiceProvider);
    final haptic = ref.read(hapticServiceProvider);

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        String query = '';
        return StatefulBuilder(
          builder: (modalCtx, setModalState) {
            final filtered = kVadyaSongs.asMap().entries.where((entry) {
              final title = SoundService.formatSongTitle(entry.value).toLowerCase();
              return title.contains(query.toLowerCase());
            }).toList();

            return Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(sheetCtx).size.height * 0.82,
              ),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1C1714) : const Color(0xFFF0EBE3),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                border: Border.all(
                  color: const Color(0xFFE8503A).withValues(alpha: isDark ? 0.4 : 0.25),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.4),
                    blurRadius: 30,
                    offset: const Offset(0, -6),
                  ),
                ],
              ),
              child: Column(
                children: [
                  Container(
                    margin: const EdgeInsets.only(top: 12, bottom: 8),
                    width: 44,
                    height: 4,
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white24 : Colors.black12,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE8503A).withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(Icons.album_rounded, color: Color(0xFFE8503A), size: 20),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Vadya Sound Library',
                                style: GoogleFonts.ubuntu(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 16,
                                  color: isDark ? Colors.white : const Color(0xFF1C1714),
                                ),
                              ),
                              Text(
                                '26 Ambient Focus & Vedic Instrumental Tracks',
                                style: GoogleFonts.ubuntu(
                                  fontSize: 11,
                                  color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF6B5E57),
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: Icon(Icons.close_rounded, size: 20, color: isDark ? Colors.white70 : Colors.black54),
                          onPressed: () => Navigator.pop(sheetCtx),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                    child: TextField(
                      style: GoogleFonts.ubuntu(fontSize: 13, color: isDark ? Colors.white : Colors.black87),
                      decoration: InputDecoration(
                        hintText: 'Search 26 tracks...',
                        hintStyle: GoogleFonts.ubuntu(fontSize: 12, color: isDark ? Colors.white38 : Colors.black38),
                        prefixIcon: const Icon(Icons.search_rounded, size: 18, color: Color(0xFFE8503A)),
                        filled: true,
                        fillColor: isDark ? const Color(0xFF2A2320) : const Color(0xFFE5DDD5),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                      ),
                      onChanged: (val) => setModalState(() => query = val),
                    ),
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: ListView.builder(
                      itemCount: filtered.length,
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      itemBuilder: (ctx, i) {
                        final entry = filtered[i];
                        final songPath = entry.value;
                        final originalIndex = entry.key;
                        final isSelected = sound.currentSong == songPath;
                        final title = SoundService.formatSongTitle(songPath);

                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Material(
                            color: isSelected
                                ? const Color(0xFFE8503A).withValues(alpha: isDark ? 0.2 : 0.12)
                                : Colors.transparent,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                              side: isSelected
                                  ? BorderSide(color: const Color(0xFFE8503A).withValues(alpha: 0.5))
                                  : BorderSide.none,
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: ListTile(
                            dense: true,
                            leading: Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? const Color(0xFFE8503A)
                                    : (isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.06)),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                isSelected ? Icons.graphic_eq_rounded : Icons.play_arrow_rounded,
                                size: 18,
                                color: isSelected ? Colors.white : (isDark ? Colors.white70 : Colors.black54),
                              ),
                            ),
                            title: Text(
                              title,
                              style: GoogleFonts.ubuntu(
                                fontSize: 13,
                                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                                color: isSelected
                                    ? const Color(0xFFE8503A)
                                    : (isDark ? Colors.white : const Color(0xFF1C1714)),
                              ),
                            ),
                            subtitle: Text(
                              'Track ${originalIndex + 1} of 26 • Focus Instrumental',
                              style: GoogleFonts.ubuntu(
                                fontSize: 10.5,
                                color: isDark ? Colors.white38 : Colors.black38,
                              ),
                            ),
                            trailing: isSelected
                                ? Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFE8503A),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: const Text(
                                      'PLAYING',
                                      style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold),
                                    ),
                                  )
                                : null,
                            onTap: () {
                              haptic.lightTap();
                              sound.playSongAt(originalIndex);
                              setModalState(() {});
                              setState(() {});
                            },
                          ),
                        ),
                      );
                    },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // ── Transport button helper ────────────────────────────────────────────────
  Widget _transportBtn({
    required IconData icon,
    required VoidCallback onTap,
    bool isPrimary = false,
    bool isDark = false,
  }) {
    const coral = Color(0xFFE8503A);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: isPrimary ? 52 : 40,
        height: isPrimary ? 52 : 40,
        decoration: BoxDecoration(
          color: isPrimary
              ? coral
              : (isDark ? const Color(0xFF2E2A28) : const Color(0xFFDDD6CE)),
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: isPrimary
                  ? coral.withValues(alpha: 0.45)
                  : Colors.black.withValues(alpha: isDark ? 0.35 : 0.12),
              blurRadius: isPrimary ? 14 : 6,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Icon(
          icon,
          size: isPrimary ? 26 : 20,
          color: isPrimary
              ? Colors.white
              : (isDark ? Colors.white70 : const Color(0xFF5C4F48)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sound = ref.watch(soundServiceProvider);
    final haptic = ref.read(hapticServiceProvider);
    final musicAsync = ref.watch(vadyaMusicProvider);
    final isMusicEnabled = musicAsync.valueOrNull ?? false;
    final volAsync = ref.watch(vadyaVolumeProvider);
    final volume = volAsync.valueOrNull ?? 0.7;

    if (sound.isPlaying) {
      if (!_vinylCtrl.isAnimating) _vinylCtrl.repeat();
    } else {
      if (_vinylCtrl.isAnimating) _vinylCtrl.stop();
    }

    // Clay palette
    const clayBg = Color(0xFFF0EBE3);
    const clayBgDark = Color(0xFF1C1714);
    const clayCard = Color(0xFFE5DDD5);
    const clayCardDark = Color(0xFF2A2320);
    const coral = Color(0xFFE8503A);

    final bgColor = isDark ? clayBgDark : clayBg;
    final cardColor = isDark ? clayCardDark : clayCard;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: isMusicEnabled
              ? coral.withValues(alpha: isDark ? 0.45 : 0.3)
              : (isDark ? Colors.white.withValues(alpha: 0.07) : Colors.black.withValues(alpha: 0.08)),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: isMusicEnabled
                ? coral.withValues(alpha: isDark ? 0.18 : 0.1)
                : Colors.black.withValues(alpha: isDark ? 0.3 : 0.06),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [

          // ── Header row ────────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 12, 10),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: coral.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.album_rounded, color: coral, size: 18),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Vadya Music Player',
                        style: GoogleFonts.ubuntu(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                          color: isDark ? Colors.white : const Color(0xFF1C1714),
                        ),
                      ),
                      Text(
                        '26 Ambient Focus & Vedic Tracks',
                        style: GoogleFonts.ubuntu(
                          fontSize: 10.5,
                          color: isDark ? const Color(0xFF9E8E87) : const Color(0xFF6B5E57),
                        ),
                      ),
                    ],
                  ),
                ),
                Switch.adaptive(
                  value: isMusicEnabled,
                  activeThumbColor: coral,
                  onChanged: (val) {
                    haptic.selectionClick();
                    ref.read(vadyaMusicProvider.notifier).toggle(val);
                    ref.read(vadyaMusicEnabledProvider.notifier).state = val;
                    if (!val) sound.stopMusic();
                    setState(() {});
                  },
                ),
              ],
            ),
          ),

          if (isMusicEnabled) ...[ 
            Divider(height: 1, color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.06)),

            // ── Turntable deck ─────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
              child: Container(
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.1),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                  child: Column(
                    children: [
                      // Top Row: Vinyl + tonearm and Track Info
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          // Vinyl + tonearm
                          SizedBox(
                            width: 80,
                            height: 80,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                // Spinning vinyl
                                AnimatedBuilder(
                                  animation: _vinylCtrl,
                                  builder: (_, __) => CustomPaint(
                                    size: const Size(76, 76),
                                    painter: _VinylPainter(_vinylCtrl.value * 2 * pi),
                                  ),
                                ),
                                // Tonearm (static positioned overlay)
                                Positioned(
                                  top: 3,
                                  right: 2,
                                  child: Transform.rotate(
                                    angle: sound.isPlaying ? 0.25 : 0.6,
                                    alignment: Alignment.topRight,
                                    child: Container(
                                      width: 2.5,
                                      height: 30,
                                      decoration: BoxDecoration(
                                        color: isDark ? const Color(0xFFCBC4BC) : const Color(0xFF8B7F78),
                                        borderRadius: BorderRadius.circular(2),
                                      ),
                                    ),
                                  ),
                                ),
                                // Tonearm pivot
                                Positioned(
                                  top: 1,
                                  right: 0,
                                  child: Container(
                                    width: 8,
                                    height: 8,
                                    decoration: BoxDecoration(
                                      color: isDark ? const Color(0xFFCBC4BC) : const Color(0xFF8B7F78),
                                      shape: BoxShape.circle,
                                      boxShadow: [
                                        BoxShadow(color: Colors.black.withValues(alpha: 0.3), blurRadius: 3),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(width: 14),

                          // Track info
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  SoundService.formatSongTitle(sound.currentSong ?? kVadyaSongs.first),
                                  style: GoogleFonts.ubuntu(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 14,
                                    color: isDark ? Colors.white : const Color(0xFF1C1714),
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 5),
                                GestureDetector(
                                  onTap: () => _showTrackPickerSheet(context),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: coral.withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      'Track ${(sound.currentSongIndex >= 0 ? sound.currentSongIndex : 0) + 1} of 26 ↗',
                                      style: GoogleFonts.ubuntu(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        color: coral,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 14),

                      // Transport controls (spacious row with zero overlap)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          _transportBtn(
                            icon: Icons.shuffle_rounded,
                            isDark: isDark,
                            onTap: () async {
                              await haptic.selectionClick();
                              if (!isMusicEnabled) {
                                await ref.read(vadyaMusicProvider.notifier).toggle(true);
                                ref.read(vadyaMusicEnabledProvider.notifier).state = true;
                              }
                              await sound.playRandomSong();
                              if (mounted) setState(() {});
                            },
                          ),
                          _transportBtn(
                            icon: Icons.skip_previous_rounded,
                            isDark: isDark,
                            onTap: () async {
                              await haptic.selectionClick();
                              if (!isMusicEnabled) {
                                await ref.read(vadyaMusicProvider.notifier).toggle(true);
                                ref.read(vadyaMusicEnabledProvider.notifier).state = true;
                              }
                              await sound.prevSong();
                              if (mounted) setState(() {});
                            },
                          ),
                          _transportBtn(
                            icon: sound.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                            isPrimary: true,
                            isDark: isDark,
                            onTap: () async {
                              await haptic.mediumImpact();
                              if (!isMusicEnabled) {
                                await ref.read(vadyaMusicProvider.notifier).toggle(true);
                                ref.read(vadyaMusicEnabledProvider.notifier).state = true;
                              }
                              await sound.togglePlayPause();
                              if (mounted) setState(() {});
                            },
                          ),
                          _transportBtn(
                            icon: Icons.skip_next_rounded,
                            isDark: isDark,
                            onTap: () async {
                              await haptic.selectionClick();
                              if (!isMusicEnabled) {
                                await ref.read(vadyaMusicProvider.notifier).toggle(true);
                                ref.read(vadyaMusicEnabledProvider.notifier).state = true;
                              }
                              await sound.nextSong();
                              if (mounted) setState(() {});
                            },
                          ),
                          _transportBtn(
                            icon: Icons.queue_music_rounded,
                            isDark: isDark,
                            onTap: () => _showTrackPickerSheet(context),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // ── Dedicated Clean Volume Slider Bar ───────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF241E1A) : const Color(0xFFDDD6CE).withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      volume == 0
                          ? Icons.volume_off_rounded
                          : volume < 0.4
                              ? Icons.volume_down_rounded
                              : Icons.volume_up_rounded,
                      size: 18,
                      color: coral,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: SliderTheme(
                        data: SliderThemeData(
                          trackHeight: 4,
                          activeTrackColor: coral,
                          inactiveTrackColor: isDark ? Colors.white12 : Colors.black12,
                          thumbColor: coral,
                          thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                          overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
                        ),
                        child: Slider(
                          value: volume,
                          onChanged: (newVol) {
                            ref.read(vadyaVolumeProvider.notifier).setVolume(newVol);
                            sound.setMusicVolume(newVol);
                          },
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${(volume * 100).toInt()}%',
                      style: GoogleFonts.ubuntu(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: isDark ? const Color(0xFFCBC4BC) : const Color(0xFF6B5E57),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}


class _EditableUserProfileCard extends ConsumerWidget {
  const _EditableUserProfileCard();

  static const List<List<Color>> _bannerGradients = [
    [Color(0xFFA8C4D0), Color(0xFFF6AA84), Color(0xFFD4B3C5)], // Atmospheric Aurora (COMMAND CENTER ID)
    [Color(0xFFFF6B6B), Color(0xFFFF8E53), Color(0xFFFE8C00)], // Sunset Peach
    [Color(0xFF6366F1), Color(0xFF4F46E5), Color(0xFF818CF8)], // Cosmic Indigo
    [Color(0xFF059669), Color(0xFF10B981), Color(0xFF34D399)], // Emerald Mint
    [Color(0xFF833AB4), Color(0xFFFD1D1D), Color(0xFFFCB045)], // Cyber Velvet
    [Color(0xFF1E293B), Color(0xFF334155), Color(0xFF0F172A)], // Obsidian Slate
    [Color(0xFF0284C7), Color(0xFF0EA5E9), Color(0xFF38BDF8)], // Oceanic Cyan
  ];

  static const List<String> _paletteNames = [
    'Atmospheric Aurora',
    'Sunset Peach',
    'Cosmic Indigo',
    'Emerald Mint',
    'Cyber Velvet',
    'Obsidian Slate',
    'Oceanic Cyan',
  ];

  void _showEditProfileDialog(BuildContext context, WidgetRef ref, UserProfile profile) {
    final nameCtrl = TextEditingController(text: profile.fullName);
    final titleCtrl = TextEditingController(text: profile.title);
    final tag1Ctrl = TextEditingController(text: profile.tag1);
    final tag2Ctrl = TextEditingController(text: profile.tag2);
    final portfolioCtrl = TextEditingController(text: profile.portfolioUrl);
    final githubCtrl = TextEditingController(text: profile.githubUrl);
    final twitterCtrl = TextEditingController(text: profile.twitterUrl);
    final linkedinCtrl = TextEditingController(text: profile.linkedinUrl);
    final discordCtrl = TextEditingController(text: profile.discordUrl);

    int selectedPalette = profile.paletteIndex.clamp(0, _bannerGradients.length - 1);
    String selectedAvatar = profile.avatarUrl;
    // Always blank on open — never expose raw CDN/OAuth token URLs in the text field.
    final customAvatarUrlCtrl = TextEditingController();

    final haptic = ref.read(hapticServiceProvider);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (context, setModalState) {
          final isDark = Theme.of(context).brightness == Brightness.dark;
          final bottomInset = MediaQuery.of(sheetCtx).viewInsets.bottom;

          return Padding(
            padding: EdgeInsets.only(bottom: bottomInset),
            child: Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.90,
              ),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF000000) : Colors.white,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
                border: Border.all(color: isDark ? Colors.white12 : const Color(0xFFE2E8F0)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.5 : 0.2),
                    blurRadius: 30,
                    offset: const Offset(0, -6),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 12),
                  // Drag handle
                  Center(
                    child: Container(
                      width: 44,
                      height: 4,
                      decoration: BoxDecoration(
                        color: isDark ? Colors.white24 : const Color(0xFFCBD5E1),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Header with Title and Save Button
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: VelvetColors.coralPeach.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(Icons.badge_rounded, color: VelvetColors.coralPeach, size: 20),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Edit Profile & Command ID',
                                style: GoogleFonts.ubuntu(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 16,
                                  color: isDark ? Colors.white : const Color(0xFF0F172A),
                                ),
                              ),
                              Text(
                                'Customize theme palette, tags & social presence',
                                style: GoogleFonts.ubuntu(
                                  fontSize: 11,
                                  color: VelvetColors.textSecondary(context),
                                ),
                              ),
                            ],
                          ),
                        ),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: VelvetColors.coralPeach,
                            foregroundColor: Colors.white,
                            elevation: 2,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
                          ),
                          onPressed: () async {
                            await haptic.successPattern();
                            await ref.read(userProfileProvider.notifier).updateProfile(
                              fullName: nameCtrl.text.trim(),
                              title: titleCtrl.text.trim(),
                              tag1: tag1Ctrl.text.trim().isNotEmpty ? tag1Ctrl.text.trim() : 'Writer',
                              tag2: tag2Ctrl.text.trim().isNotEmpty ? tag2Ctrl.text.trim() : 'Golden User',
                              portfolioUrl: portfolioCtrl.text.trim(),
                              githubUrl: githubCtrl.text.trim(),
                              twitterUrl: twitterCtrl.text.trim(),
                              linkedinUrl: linkedinCtrl.text.trim(),
                              discordUrl: discordCtrl.text.trim(),
                              avatarUrl: selectedAvatar,
                              paletteIndex: selectedPalette,
                            );
                            if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                            if (context.mounted) {
                              GlassSnackBar.show(context, 'Profile updated!');
                            }
                          },
                          child: Text(
                            'Save',
                            style: GoogleFonts.ubuntu(fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Divider(height: 1, color: isDark ? Colors.white10 : const Color(0xFFE2E8F0)),

                  // Scrollable Content
                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                      physics: const BouncingScrollPhysics(),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // 1. Color Palette Selector (COMMAND CENTER ID.jfif)
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Workspace Palette',
                                style: GoogleFonts.ubuntu(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                  color: isDark ? Colors.white : const Color(0xFF0F172A),
                                ),
                              ),
                              Text(
                                _paletteNames[selectedPalette],
                                style: GoogleFonts.ubuntu(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 11,
                                  color: VelvetColors.coralPeach,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          SizedBox(
                            height: 48,
                            child: ListView.builder(
                              scrollDirection: Axis.horizontal,
                              itemCount: _bannerGradients.length,
                              itemBuilder: (context, idx) {
                                final isSel = selectedPalette == idx;
                                return GestureDetector(
                                  onTap: () {
                                    haptic.lightTap();
                                    setModalState(() => selectedPalette = idx);
                                  },
                                  child: Container(
                                    width: 64,
                                    margin: const EdgeInsets.only(right: 10),
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: _bannerGradients[idx],
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                      ),
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: isSel ? Colors.white : Colors.transparent,
                                        width: isSel ? 2.5 : 1,
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: _bannerGradients[idx].first.withValues(alpha: isSel ? 0.6 : 0.2),
                                          blurRadius: isSel ? 10 : 4,
                                          offset: const Offset(0, 2),
                                        ),
                                      ],
                                    ),
                                    child: isSel
                                        ? const Center(
                                            child: Icon(Icons.check_rounded, color: Colors.white, size: 20),
                                          )
                                        : null,
                                  ),
                                );
                              },
                            ),
                          ),
                          const SizedBox(height: 20),

                          // 2. Avatar Persona Selector + Google Photo Sync + Custom Photo URL
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Avatar Persona',
                                style: GoogleFonts.ubuntu(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                  color: isDark ? Colors.white : const Color(0xFF0F172A),
                                ),
                              ),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  // GitHub Photo Option if connected
                                  if (ref.read(gitHubAuthServiceProvider).avatarUrl != null &&
                                      ref.read(gitHubAuthServiceProvider).avatarUrl!.isNotEmpty)
                                    Padding(
                                      padding: const EdgeInsets.only(right: 6),
                                      child: InkWell(
                                        onTap: () {
                                          haptic.lightTap();
                                          final ghPhoto = ref.read(gitHubAuthServiceProvider).avatarUrl!;
                                          setModalState(() {
                                            selectedAvatar = ghPhoto;
                                            // Do NOT populate the text field with the raw GitHub CDN URL.
                                            // The URL is stored in selectedAvatar only; exposing it in
                                            // an editable field would look broken and leak a CDN token.
                                            customAvatarUrlCtrl.clear();
                                          });
                                          GlassSnackBar.show(context, 'GitHub Avatar selected!');
                                        },
                                        borderRadius: BorderRadius.circular(10),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF6366F1).withValues(alpha: 0.12),
                                            borderRadius: BorderRadius.circular(10),
                                            border: Border.all(color: const Color(0xFF6366F1).withValues(alpha: 0.4)),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              const Icon(Icons.code_rounded, size: 13, color: Color(0xFF6366F1)),
                                              const SizedBox(width: 4),
                                              Text(
                                                'GitHub',
                                                style: GoogleFonts.ubuntu(
                                                  fontSize: 10.5,
                                                  fontWeight: FontWeight.bold,
                                                  color: const Color(0xFF6366F1),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),

                                  // Google Photo Sync
                                  InkWell(
                                    onTap: () async {
                                      await haptic.lightTap();
                                      if (context.mounted) {
                                        GlassSnackBar.show(context, 'Syncing Google Account Photo...');
                                      }
                                      final result = await ref.read(userProfileProvider.notifier).syncGooglePhotoDetailed();
                                      if (!context.mounted) return;
                                      if (result.success && result.photoUrl != null && result.photoUrl!.isNotEmpty) {
                                        setModalState(() {
                                          selectedAvatar = result.photoUrl!;
                                          // Intentionally do NOT populate the text field with the
                                          // raw Google URL — that would expose a private CDN token
                                          // to the user. The URL is stored in selectedAvatar only.
                                          customAvatarUrlCtrl.clear();
                                        });
                                        GlassSnackBar.show(context, 'Google Photo linked successfully!');
                                      } else if (result.errorMessage != null) {
                                        GlassSnackBar.show(context, result.errorMessage!);
                                      }
                                    },
                                    borderRadius: BorderRadius.circular(10),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                                      decoration: BoxDecoration(
                                        color: VelvetColors.coralPeach.withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(color: VelvetColors.coralPeach.withValues(alpha: 0.4)),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(Icons.cloud_sync_rounded, size: 14, color: VelvetColors.coralPeach),
                                          const SizedBox(width: 4),
                                          Text(
                                            'Google Photo',
                                            style: GoogleFonts.ubuntu(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.bold,
                                              color: VelvetColors.coralPeach,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),

                          // Emoji Avatars Row
                          SizedBox(
                            height: 42,
                            child: ListView(
                              scrollDirection: Axis.horizontal,
                              children: [
                                for (final emoji in ['AI', 'PRO', 'FOX', 'GO', 'DEV', 'UI', 'FAST', 'SEC', 'MIND', 'CAT', 'LAB', 'STAR'])
                                  Padding(
                                    padding: const EdgeInsets.only(right: 8),
                                    child: InkWell(
                                      onTap: () {
                                        haptic.lightTap();
                                        setModalState(() {
                                          selectedAvatar = emoji;
                                          customAvatarUrlCtrl.clear();
                                        });
                                      },
                                      borderRadius: BorderRadius.circular(12),
                                      child: Container(
                                        width: 42,
                                        height: 42,
                                        decoration: BoxDecoration(
                                          color: selectedAvatar == emoji
                                              ? VelvetColors.coralPeach.withValues(alpha: 0.25)
                                              : (isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9)),
                                          borderRadius: BorderRadius.circular(12),
                                          border: Border.all(
                                            color: selectedAvatar == emoji
                                                ? VelvetColors.coralPeach
                                                : (isDark ? Colors.white12 : const Color(0xFFE2E8F0)),
                                          ),
                                        ),
                                        child: Center(
                                          child: ProfessionalIcon(emoji, size: 20),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),

                          // Custom Image URL input with Live Preview and Apply.
                          // When a synced photo is active (Google/GitHub) but the text field is empty,
                          // show a clean "Photo Active" banner instead of a confusing empty
                          // coral-bordered input that looks broken.
                          if (selectedAvatar.startsWith('http') && customAvatarUrlCtrl.text.isEmpty)
                            // ── Synced photo active — show status chip ──────────────────────────
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              decoration: BoxDecoration(
                                color: Colors.green.withValues(alpha: isDark ? 0.12 : 0.08),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.green.withValues(alpha: 0.35)),
                              ),
                              child: Row(
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: Image.network(
                                      selectedAvatar,
                                      width: 32,
                                      height: 32,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) => const Icon(
                                        Icons.broken_image_rounded,
                                        size: 20,
                                        color: Colors.grey,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Synced Photo Active',
                                          style: GoogleFonts.ubuntu(
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.green.shade600,
                                          ),
                                        ),
                                        Text(
                                          'Linked from Google / GitHub — tap below to change',
                                          style: GoogleFonts.ubuntu(
                                            fontSize: 10.5,
                                            color: VelvetColors.textSecondary(context),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    onPressed: () {
                                      haptic.lightTap();
                                      setModalState(() {
                                        selectedAvatar = '';
                                        customAvatarUrlCtrl.clear();
                                      });
                                    },
                                    icon: Icon(
                                      Icons.close_rounded,
                                      size: 16,
                                      color: VelvetColors.textSecondary(context),
                                    ),
                                    tooltip: 'Remove synced photo',
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(),
                                  ),
                                ],
                              ),
                            )
                          else
                            // Custom URL input is handled internally — not shown to user
                            const SizedBox.shrink(),
                          const SizedBox(height: 20),

                          // 3. Identity Details & Customizable Badges
                          Text(
                            'Identity & Custom Badges',
                            style: GoogleFonts.ubuntu(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                              color: isDark ? Colors.white : const Color(0xFF0F172A),
                            ),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: nameCtrl,
                            style: GoogleFonts.ubuntu(fontSize: 14, color: isDark ? Colors.white : const Color(0xFF0F172A)),
                            decoration: _buildInputDecoration(context, 'Full Name', 'e.g. Alex Mercer', Icons.person_outline_rounded, isDark),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: tag1Ctrl,
                                  style: GoogleFonts.ubuntu(fontSize: 13, color: isDark ? Colors.white : const Color(0xFF0F172A)),
                                  decoration: _buildInputDecoration(context, 'Primary Tag', 'e.g. Writer', Icons.label_outline_rounded, isDark),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: TextField(
                                  controller: tag2Ctrl,
                                  style: GoogleFonts.ubuntu(fontSize: 13, color: isDark ? Colors.white : const Color(0xFF0F172A)),
                                  decoration: _buildInputDecoration(context, 'Status Tag', 'e.g. Golden User ⭐', Icons.stars_rounded, isDark),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 20),

                          // 4. Bio & Manifesto
                          Text(
                            'Bio & Manifesto',
                            style: GoogleFonts.ubuntu(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                              color: isDark ? Colors.white : const Color(0xFF0F172A),
                            ),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: titleCtrl,
                            maxLines: 2,
                            style: GoogleFonts.ubuntu(fontSize: 13.5, color: isDark ? Colors.white : const Color(0xFF0F172A)),
                            decoration: _buildInputDecoration(context, 'Personal Bio', 'Tell your story...', Icons.notes_rounded, isDark),
                          ),
                          const SizedBox(height: 10),
                          SizedBox(
                            height: 32,
                            child: ListView.builder(
                              scrollDirection: Axis.horizontal,
                              itemCount: kBioPresets.length,
                              itemBuilder: (context, idx) {
                                final bio = kBioPresets[idx];
                                return Padding(
                                  padding: const EdgeInsets.only(right: 6),
                                  child: ActionChip(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 0),
                                    label: Text(
                                      bio,
                                      style: GoogleFonts.ubuntu(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w600,
                                        color: isDark ? const Color(0xFFCBD5E1) : const Color(0xFF475569),
                                      ),
                                    ),
                                    backgroundColor: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
                                    side: BorderSide(color: isDark ? Colors.white12 : const Color(0xFFE2E8F0)),
                                    onPressed: () {
                                      haptic.lightTap();
                                      titleCtrl.text = bio;
                                      setModalState(() {});
                                    },
                                  ),
                                );
                              },
                            ),
                          ),
                          const SizedBox(height: 20),

                          // 5. Social Presence Matrix
                          Text(
                            'Social Links Matrix',
                            style: GoogleFonts.ubuntu(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                              color: isDark ? Colors.white : const Color(0xFF0F172A),
                            ),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: githubCtrl,
                            style: GoogleFonts.ubuntu(fontSize: 13.5, color: isDark ? Colors.white : const Color(0xFF0F172A)),
                            decoration: _buildInputDecoration(context, 'GitHub Profile URL', 'https://github.com/...', Icons.code_rounded, isDark),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: linkedinCtrl,
                            style: GoogleFonts.ubuntu(fontSize: 13.5, color: isDark ? Colors.white : const Color(0xFF0F172A)),
                            decoration: _buildInputDecoration(context, 'LinkedIn URL', 'https://linkedin.com/in/...', Icons.business_center_outlined, isDark),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: twitterCtrl,
                            style: GoogleFonts.ubuntu(fontSize: 13.5, color: isDark ? Colors.white : const Color(0xFF0F172A)),
                            decoration: _buildInputDecoration(context, 'Twitter / X Profile', 'https://x.com/...', Icons.alternate_email_rounded, isDark),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: portfolioCtrl,
                            style: GoogleFonts.ubuntu(fontSize: 13.5, color: isDark ? Colors.white : const Color(0xFF0F172A)),
                            decoration: _buildInputDecoration(context, 'Portfolio / Website URL', 'https://...', Icons.language_rounded, isDark),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: discordCtrl,
                            style: GoogleFonts.ubuntu(fontSize: 13.5, color: isDark ? Colors.white : const Color(0xFF0F172A)),
                            decoration: _buildInputDecoration(context, 'Discord Handle / Invite', 'username#0000 or discord.gg/...', Icons.forum_outlined, isDark),
                          ),
                          const SizedBox(height: 24),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  static InputDecoration _buildInputDecoration(
    BuildContext context,
    String label,
    String hint,
    IconData icon,
    bool isDark,
  ) {
    return InputDecoration(
      labelText: label,
      labelStyle: GoogleFonts.ubuntu(color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B), fontSize: 12),
      hintText: hint,
      hintStyle: GoogleFonts.ubuntu(color: isDark ? Colors.white24 : const Color(0xFF94A3B8), fontSize: 12),
      prefixIcon: Icon(icon, size: 18, color: VelvetColors.coralPeach),
      filled: true,
      fillColor: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: isDark ? Colors.white12 : const Color(0xFFE2E8F0))),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: isDark ? Colors.white12 : const Color(0xFFE2E8F0))),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: VelvetColors.coralPeach, width: 1.5)),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(userProfileProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final haptic = ref.read(hapticServiceProvider);

    final initials = profile.displayName.isNotEmpty
        ? profile.displayName
            .split(' ')
            .where((e) => e.isNotEmpty)
            .map((e) => e[0])
            .take(2)
            .join()
            .toUpperCase()
        : 'CC';

    final innerSurface = isDark ? const Color(0xFF131823) : Colors.white;
    final paletteIdx = profile.paletteIndex.clamp(0, _bannerGradients.length - 1);
    final cardGradient = _bannerGradients[paletteIdx];

    // Check if any social links are set
    final hasSocials = profile.githubUrl.isNotEmpty ||
        profile.linkedinUrl.isNotEmpty ||
        profile.twitterUrl.isNotEmpty ||
        profile.portfolioUrl.isNotEmpty ||
        profile.discordUrl.isNotEmpty;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(34),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? [
                  cardGradient.first.withValues(alpha: 0.40),
                  cardGradient[1].withValues(alpha: 0.28),
                  cardGradient.last.withValues(alpha: 0.40),
                ]
              : cardGradient,
        ),
        boxShadow: [
          BoxShadow(
            color: cardGradient.first.withValues(alpha: isDark ? 0.35 : 0.25),
            blurRadius: 28,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(14, 42, 14, 14),
      child: Container(
        decoration: BoxDecoration(
          color: innerSurface,
          borderRadius: BorderRadius.circular(26),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.4 : 0.08),
              blurRadius: 20,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Row: Avatar + Straight User Name & Category Badges
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Circular Avatar
                Container(
                  width: 66,
                  height: 66,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isDark ? const Color(0xFF111114) : const Color(0xFFF1F5F9),
                    border: Border.all(
                      color: isDark ? Colors.white12 : const Color(0xFFE2E8F0),
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.10),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: ClipOval(
                    child: _buildAvatarWidget(profile, initials, isDark),
                  ),
                ),
                const SizedBox(width: 14),
                // Straight User Name + Tag Badges
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        profile.displayName.isNotEmpty ? profile.displayName : 'Workspace Owner',
                        style: GoogleFonts.ubuntu(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                          color: isDark ? Colors.white : const Color(0xFF111827),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          _buildTagPill(
                            profile.tag1.isNotEmpty ? profile.tag1 : 'Writer',
                            bgColor: isDark ? const Color(0xFF282A45) : const Color(0xFFEAEBFA),
                            textColor: isDark ? const Color(0xFFA5B4FC) : const Color(0xFF5C64C0),
                          ),
                          _buildTagPill(
                            profile.tag2.isNotEmpty ? profile.tag2 : 'Golden User',
                            bgColor: isDark ? const Color(0xFF3B3224) : const Color(0xFFFBF3DF),
                            textColor: isDark ? const Color(0xFFFDE047) : const Color(0xFFA47B2C),
                          ),
                          // Founding Pioneer badge chip (tappable to view or claim)
                          FutureBuilder<bool>(
                            future: PreRegisterRewardService.isClaimed(),
                            builder: (context, snap) {
                              final isClaimed = snap.data == true;
                              return GestureDetector(
                                onTap: () => PreRegisterRewardDialog.showManual(context),
                                child: isClaimed
                                    ? _buildPioneerBadge()
                                    : _buildClaimPioneerChip(isDark),
                              );
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            // Bio / Description
            const SizedBox(height: 14),
            Text(
              profile.title.isNotEmpty
                  ? profile.title
                  : 'I write short stories and fanfiction for the most popular fandoms',
              style: GoogleFonts.ubuntu(
                fontSize: 12.5,
                height: 1.45,
                color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
              ),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
            if (hasSocials) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  if (profile.githubUrl.isNotEmpty)
                    _buildSocialPill(
                      context,
                      icon: Icons.code_rounded,
                      label: 'GitHub',
                      color: const Color(0xFF6366F1),
                      isDark: isDark,
                      onTap: () => _launchExternalUrl(context, profile.githubUrl),
                    ),
                  if (profile.linkedinUrl.isNotEmpty)
                    _buildSocialPill(
                      context,
                      icon: Icons.business_center_outlined,
                      label: 'LinkedIn',
                      color: const Color(0xFF0A66C2),
                      isDark: isDark,
                      onTap: () => _launchExternalUrl(context, profile.linkedinUrl),
                    ),
                  if (profile.twitterUrl.isNotEmpty)
                    _buildSocialPill(
                      context,
                      icon: Icons.alternate_email_rounded,
                      label: 'Twitter / X',
                      color: const Color(0xFF1DA1F2),
                      isDark: isDark,
                      onTap: () => _launchExternalUrl(context, profile.twitterUrl),
                    ),
                  if (profile.portfolioUrl.isNotEmpty)
                    _buildSocialPill(
                      context,
                      icon: Icons.language_rounded,
                      label: 'Portfolio',
                      color: const Color(0xFF10B981),
                      isDark: isDark,
                      onTap: () => _launchExternalUrl(context, profile.portfolioUrl),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 18),
            // Action Row: Black Pill Button + 2 Circular Buttons
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () {
                      haptic.lightTap();
                      _showEditProfileDialog(context, ref, profile);
                    },
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      height: 42,
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF1E1E24) : const Color(0xFF0F172A),
                        borderRadius: BorderRadius.circular(14),
                        border: isDark ? Border.all(color: Colors.white12) : null,
                      ),
                      child: Center(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.edit_outlined, size: 16, color: Colors.white),
                            const SizedBox(width: 6),
                            Text(
                              'Edit Profile & ID',
                              style: GoogleFonts.ubuntu(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                _buildCircularIconBtn(
                  context,
                  icon: Icons.mail_outline_rounded,
                  tooltip: 'Portfolio & Links',
                  onTap: () {
                    haptic.lightTap();
                    if (profile.portfolioUrl.isNotEmpty) {
                      _launchExternalUrl(context, profile.portfolioUrl);
                    } else {
                      _showEditProfileDialog(context, ref, profile);
                    }
                  },
                  isDark: isDark,
                ),
                const SizedBox(width: 8),
                _buildCircularIconBtn(
                  context,
                  icon: Icons.notifications_none_rounded,
                  tooltip: 'Daily Reminders & Notifications',
                  onTap: () {
                    haptic.lightTap();
                    GlassSnackBar.show(context, 'Notifications are now active');
                  },
                  isDark: isDark,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTagPill(
    String label, {
    required Color bgColor,
    required Color textColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3.5),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        label,
        style: GoogleFonts.ubuntu(
          fontSize: 10.5,
          fontWeight: FontWeight.bold,
          color: textColor,
        ),
      ),
    );
  }

  Widget _buildPioneerBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        gradient: const LinearGradient(
          colors: [Color(0xFF7A5C00), Color(0xFFBF9000), Color(0xFF7A5C00)],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFFFD700).withValues(alpha: 0.35),
            blurRadius: 8,
            spreadRadius: 1,
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppLottie.medalBadge(size: 20, repeat: true),
          const SizedBox(width: 4),
          Text(
            'Founding Pioneer',
            style: GoogleFonts.ubuntu(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: const Color(0xFFFFE566),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildClaimPioneerChip(bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFEAB308).withValues(alpha: isDark ? 0.22 : 0.15),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFFFBBF24).withValues(alpha: 0.8),
          width: 1.2,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const ProfessionalIcon('GIFT', size: 12),
          const SizedBox(width: 5),
          Text(
            'Claim Pioneer Badge',
            style: GoogleFonts.ubuntu(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: isDark ? const Color(0xFFFDE047) : const Color(0xFFB45309),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAvatarWidget(UserProfile profile, String initials, bool isDark) {
    final avatar = profile.avatarUrl.trim();
    final isHttp = avatar.startsWith('http');
    final isAsset = avatar.startsWith('assets/');
    final isEmoji = avatar.isNotEmpty && !isHttp && !isAsset && avatar.runes.length <= 4;

    if (isHttp) {
      return Image.network(
        avatar,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _buildAvatarFallback(initials, isDark),
      );
    } else if (isAsset) {
      return Image.asset(
        avatar,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _buildAvatarFallback(initials, isDark),
      );
    } else if (isEmoji) {
      return Container(
        color: isDark ? const Color(0xFF111114) : const Color(0xFFF1F5F9),
        alignment: Alignment.center,
        child: ProfessionalIcon(
          avatar,
          size: 30,
          color: VelvetColors.coralPeach,
        ),
      );
    } else {
      return _buildAvatarFallback(initials, isDark);
    }
  }

  Widget _buildSocialPill(
    BuildContext context, {
    required IconData icon,
    required String label,
    required Color color,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: isDark ? 0.15 : 0.08),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: isDark ? 0.35 : 0.2)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: color),
            const SizedBox(width: 4),
            Text(
              label,
              style: GoogleFonts.ubuntu(
                fontSize: 10.5,
                fontWeight: FontWeight.bold,
                color: isDark ? Colors.white70 : const Color(0xFF334155),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAvatarFallback(String initials, bool isDark) {
    return Container(
      color: isDark ? const Color(0xFF111114) : const Color(0xFFF1F5F9),
      child: Center(
        child: Text(
          initials,
          style: GoogleFonts.ubuntu(
            fontWeight: FontWeight.w900,
            fontSize: 22,
            color: const Color(0xFFF97316),
          ),
        ),
      ),
    );
  }

  Widget _buildCircularIconBtn(
    BuildContext context, {
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
    required bool isDark,
    Color? iconColor,
    Color? bgColor,
    Color? borderColor,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: bgColor ?? (isDark ? const Color(0xFF1E293B) : Colors.white),
            border: Border.all(
              color: borderColor ?? (isDark ? Colors.white12 : const Color(0xFFE2E8F0)),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.05),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Center(
            child: Icon(
              icon,
              size: 20,
              color: iconColor ?? (isDark ? const Color(0xFFE2E8F0) : const Color(0xFF475569)),
            ),
          ),
        ),
      ),
    );
  }
}

void _showFontPickerSheet(BuildContext context, WidgetRef ref) {
  showModalBottomSheet(
    context: context,
    useRootNavigator: true,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (sheetCtx) {
      final haptic = ref.read(hapticServiceProvider);
      const currentSampleText = 'Aa Bb Cc 0123456789 · Clean, balanced workspace typography';

      return StatefulBuilder(
        builder: (modalCtx, setModalState) {
          final currentFont = ref.watch(appFontProvider);
          final isDark = Theme.of(context).brightness == Brightness.dark;

          final Map<AppFontFamily, (String, Color)> fontMeta = {
            AppFontFamily.ubuntu: ('Sans-Serif', const Color(0xFFF59E0B)),
            AppFontFamily.sfPro: ('Cupertino', const Color(0xFF6366F1)),
            AppFontFamily.jetbrainsMono: ('Monospace', const Color(0xFF10B981)),
            AppFontFamily.plusJakartaSans: ('Modern Sans', const Color(0xFF06B6D4)),
            AppFontFamily.inter: ('UI Standard', const Color(0xFF8B5CF6)),
            AppFontFamily.sora: ('Futuristic', const Color(0xFFEC4899)),
            AppFontFamily.unifora: ('Serif', const Color(0xFFD97706)),
            AppFontFamily.waltograph: ('Script', const Color(0xFFEF4444)),
          };

          return SafeArea(
            child: Container(
              margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(sheetCtx).size.height * 0.88,
              ),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF000000) : Colors.white,
                borderRadius: BorderRadius.circular(28),
                border: Border.all(
                  color: VelvetColors.periwinkle.withValues(alpha: isDark ? 0.4 : 0.3),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.35),
                    blurRadius: 30,
                    offset: const Offset(0, -6),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Handle
                  Center(
                    child: Container(
                      margin: const EdgeInsets.only(top: 12, bottom: 6),
                      width: 44,
                      height: 4,
                      decoration: BoxDecoration(
                        color: isDark ? Colors.white24 : Colors.black12,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  // Header
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 10, 12, 0),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: VelvetColors.periwinkle.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(Icons.font_download_rounded, color: VelvetColors.periwinkle, size: 22),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Typography Studio',
                                style: GoogleFonts.ubuntu(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 17,
                                  color: isDark ? Colors.white : const Color(0xFF0F172A),
                                ),
                              ),
                              Text(
                                'Current: ${currentFont.displayName} • Tap any typeface to apply',
                                style: GoogleFonts.ubuntu(
                                  fontSize: 11,
                                  color: VelvetColors.periwinkle,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: Icon(Icons.close_rounded, size: 20, color: isDark ? Colors.white70 : Colors.black54),
                          onPressed: () => Navigator.pop(sheetCtx),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Divider(height: 1),
                  // Full-Width Specimen Cards List
                  Flexible(
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
                      physics: const BouncingScrollPhysics(),
                      itemCount: AppFontFamily.values.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (ctx, i) {
                        final f = AppFontFamily.values[i];
                        final isSelected = f == currentFont;
                        final meta = fontMeta[f] ?? ('Sans', VelvetColors.coralPeach);
                        final badgeLabel = meta.$1;
                        final badgeColor = meta.$2;
                        final previewStyle = f.getPreviewTextStyle(context);

                        return InkWell(
                          onTap: () {
                            haptic.mediumImpact();
                            ref.read(appFontProvider.notifier).setFont(f);
                            Navigator.pop(sheetCtx);
                            GlassSnackBar.show(context, '${f.displayName} typography applied across Pariyojana');
                          },
                          borderRadius: BorderRadius.circular(20),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            width: double.infinity,
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? VelvetColors.periwinkle.withValues(alpha: isDark ? 0.18 : 0.08)
                                  : (isDark ? const Color(0xFF1A2130) : const Color(0xFFF8FAFC)),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: isSelected
                                    ? VelvetColors.periwinkle
                                    : (isDark ? Colors.white12 : const Color(0xFFE2E8F0)),
                                width: isSelected ? 2 : 1,
                              ),
                              boxShadow: isSelected
                                  ? [
                                      BoxShadow(
                                        color: VelvetColors.periwinkle.withValues(alpha: 0.22),
                                        blurRadius: 14,
                                        offset: const Offset(0, 4),
                                      ),
                                    ]
                                  : null,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Top row: Font Name + Category Badge + Active status
                                Row(
                                  children: [
                                    Text(
                                      f.displayName,
                                      style: previewStyle.copyWith(
                                        fontSize: 17,
                                        fontWeight: FontWeight.bold,
                                        color: isDark ? Colors.white : const Color(0xFF0F172A),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: badgeColor.withValues(alpha: 0.15),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        badgeLabel,
                                        style: GoogleFonts.ubuntu(
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.bold,
                                          color: badgeColor,
                                        ),
                                      ),
                                    ),
                                    const Spacer(),
                                    if (isSelected)
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: VelvetColors.periwinkle,
                                          borderRadius: BorderRadius.circular(12),
                                        ),
                                        child: const Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(Icons.check, size: 12, color: Colors.white),
                                            SizedBox(width: 4),
                                            Text(
                                              'ACTIVE',
                                              style: TextStyle(
                                                color: Colors.white,
                                                fontSize: 9.5,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ],
                                        ),
                                      )
                                    else
                                      Text(
                                        'Tap to apply',
                                        style: GoogleFonts.ubuntu(
                                          fontSize: 10,
                                          color: isDark ? Colors.white38 : Colors.black38,
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                // Glyph Showcase
                                Text(
                                  'Aa Bb Gg 123 & ? !',
                                  style: previewStyle.copyWith(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w700,
                                    color: isSelected
                                        ? VelvetColors.periwinkle
                                        : (isDark ? Colors.white70 : const Color(0xFF334155)),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                // Live Sample Sentence
                                Text(
                                  currentSampleText,
                                  style: previewStyle.copyWith(
                                    fontSize: 13,
                                    height: 1.45,
                                    color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF475569),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                // Description
                                Text(
                                  f.description,
                                  style: GoogleFonts.ubuntu(
                                    fontSize: 10.5,
                                    color: isDark ? Colors.white38 : Colors.black45,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
}

class _NothingPhoneGlyphSettingsTile extends StatefulWidget {
  const _NothingPhoneGlyphSettingsTile();

  @override
  State<_NothingPhoneGlyphSettingsTile> createState() => _NothingPhoneGlyphSettingsTileState();
}

class _NothingPhoneGlyphSettingsTileState extends State<_NothingPhoneGlyphSettingsTile> {
  bool _masterEnabled = true;
  bool _progressEnabled = true;
  bool _urgencyEnabled = true;
  bool _deadlineEnabled = true;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _loadPrefs();
  }

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() {
        _masterEnabled = prefs.getBool('nothing_glyph_master_enabled') ?? true;
        _progressEnabled = prefs.getBool('nothing_glyph_progress_enabled') ?? true;
        _urgencyEnabled = prefs.getBool('nothing_glyph_urgency_enabled') ?? true;
        _deadlineEnabled = prefs.getBool('nothing_glyph_deadline_enabled') ?? true;
        _loaded = true;
      });
    }
  }

  Future<void> _setPref(String key, bool val) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(key, val);
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) return const SizedBox.shrink();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E2430) : const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: _masterEnabled
              ? const Color(0xFFE50914).withValues(alpha: isDark ? 0.6 : 0.4)
              : (isDark ? Colors.white12 : Colors.black12),
          width: 1.5,
        ),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: Nothing Glyph branding + master toggle
          Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: _masterEnabled ? const Color(0xFFE50914) : Colors.grey,
                  shape: BoxShape.circle,
                  boxShadow: _masterEnabled
                      ? [
                          BoxShadow(
                            color: const Color(0xFFE50914).withValues(alpha: 0.6),
                            blurRadius: 8,
                            spreadRadius: 2,
                          )
                        ]
                      : null,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Nothing Glyph Interface',
                      style: GoogleFonts.ubuntu(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                        color: isDark ? Colors.white : const Color(0xFF0F172A),
                      ),
                    ),
                    Text(
                      'Back LED lighting synchronization',
                      style: GoogleFonts.ubuntu(
                        fontSize: 10.5,
                        color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              ),
              Switch(
                value: _masterEnabled,
                onChanged: (val) async {
                  setState(() => _masterEnabled = val);
                  await _setPref('nothing_glyph_master_enabled', val);
                  if (!val) {
                    await GlyphChannel.turnOff();
                  }
                  if (context.mounted) {
                    GlassSnackBar.show(
                      context,
                      val ?'Nothing Glyph LEDs Enabled' : 'Glyph LEDs Turned Off',
                    );
                  }
                },
                activeThumbColor: const Color(0xFFE50914),
                activeTrackColor: const Color(0xFFE50914).withValues(alpha: 0.4),
              ),
            ],
          ),

          if (_masterEnabled) ...[
            const SizedBox(height: 12),
            const Divider(height: 1),
            const SizedBox(height: 10),

            _buildSubToggle(
              isDark: isDark,
              icon: Icons.donut_large_rounded,
              title: 'Daily Progress Ring',
              subtitle: 'LED arc indicates completed vs pending daily goals',
              value: _progressEnabled,
              onChanged: (val) async {
                setState(() => _progressEnabled = val);
                await _setPref('nothing_glyph_progress_enabled', val);
              },
            ),
            const SizedBox(height: 8),

            _buildSubToggle(
              isDark: isDark,
              icon: Icons.bolt_rounded,
              title: 'Urgent Task Pulse',
              subtitle: 'Dual light pulse when high priority task is due',
              value: _urgencyEnabled,
              onChanged: (val) async {
                setState(() => _urgencyEnabled = val);
                await _setPref('nothing_glyph_urgency_enabled', val);
              },
            ),
            const SizedBox(height: 8),

            _buildSubToggle(
              isDark: isDark,
              icon: Icons.timer_outlined,
              title: '1-Hour Deadline Warning',
              subtitle: 'Subtle periodic illumination within 60 mins of cutoff',
              value: _deadlineEnabled,
              onChanged: (val) async {
                setState(() => _deadlineEnabled = val);
                await _setPref('nothing_glyph_deadline_enabled', val);
              },
            ),
            const SizedBox(height: 12),

            Center(
              child: TextButton.icon(
                onPressed: () async {
                  await GlyphChannel.pulseUrgency();
                  if (context.mounted) {
                    GlassSnackBar.show(context, 'Glyph Pulse Triggered on back LEDs!');
                  }
                },
                icon: const Icon(Icons.flash_on_rounded, size: 14, color: Color(0xFFE50914)),
                label: Text(
                  'Test Glyph Flash',
                  style: GoogleFonts.ubuntu(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFFE50914),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSubToggle({
    required bool isDark,
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Row(
      children: [
        Icon(icon, size: 18, color: value ? const Color(0xFFE50914) : (isDark ? Colors.white38 : Colors.black38)),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: GoogleFonts.ubuntu(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: isDark ? Colors.white : const Color(0xFF0F172A),
                ),
              ),
              Text(
                subtitle,
                style: GoogleFonts.ubuntu(
                  fontSize: 10,
                  color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                ),
              ),
            ],
          ),
        ),
        Switch(
          value: value,
          onChanged: onChanged,
          activeThumbColor: const Color(0xFFE50914),
          activeTrackColor: const Color(0xFFE50914).withValues(alpha: 0.3),
        ),
      ],
    );
  }
}


