import 'dart:async';
import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/router/router.dart';
import 'core/theme/velvet_theme.dart';
import 'core/theme/font_provider.dart' hide secureStorageProvider;
import 'core/theme/velvet_colors.dart';
import 'core/security/auth_service.dart';
import 'core/database/database.dart';
import 'core/notifications/notification_service.dart';
import 'core/services/update_checker_service.dart';
import 'core/services/play_inline_install_service.dart';
import 'features/project_tracker/presentation/providers/project_provider.dart';
import 'features/research_tracker/presentation/providers/research_provider.dart';
import 'features/job_tracker/presentation/providers/job_provider.dart';
import 'features/ai_agents/domain/agent_gateway.dart';
import 'core/sounds/sound_service.dart';
import 'core/display/fps_overlay_badge.dart';
import 'core/diagnostics/crashlytics_service.dart';

class VelvetApp extends ConsumerStatefulWidget {
  const VelvetApp({super.key});

  @override
  ConsumerState<VelvetApp> createState() => _VelvetAppState();
}

class _VelvetAppState extends ConsumerState<VelvetApp> with WidgetsBindingObserver {
  StreamSubscription<Uri>? _linkSub;
  DateTime? _lastScheduleAt;
  DateTime? _backgroundedAt;
  bool _isAppActive = true;
  static const _autoLockDuration = Duration(minutes: 5);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initDeepLinks();
    // Avoid triggering permission dialogs/Keystore reads on boot while BiometricPrompt is opening;
    // ref.listen below arms schedules cleanly upon unlock.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && ref.read(authServiceProvider) == AuthStatus.unlocked) {
        _triggerNotificationScheduling(ref);
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    CrashlyticsService.instance.logBreadcrumb('[Lifecycle] ${state.name}');
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden) {
      if (_isAppActive && mounted) setState(() => _isAppActive = false);
      _backgroundedAt ??= DateTime.now();
      // Safely flush the SQLite WAL buffer so background tasks see consistent data
      // and Android's low-memory killer doesn't leave an uncheckpointed WAL file.
      try {
        ref.read(databaseProvider)?.checkpoint();
      } catch (_) {}
    } else if (state == AppLifecycleState.resumed) {
      if (!_isAppActive && mounted) setState(() => _isAppActive = true);
      _triggerNotificationScheduling(ref);
      if (_backgroundedAt != null) {
        final elapsed = DateTime.now().difference(_backgroundedAt!);
        if (elapsed >= _autoLockDuration) {
          ref.read(authServiceProvider.notifier).lock();
          try {
            ref.read(soundServiceProvider).pauseMusic();
          } catch (_) {}
          ref.read(routerProvider).go('/pin_login');
        }
        _backgroundedAt = null;
      }
    }
  }

  void _initDeepLinks() {
    final appLinks = AppLinks();
    // Handle links when app is already running (hot-resume from browser OAuth)
    _linkSub = appLinks.uriLinkStream.listen(_handleIncomingLink);
    // Handle the link that cold-started the app (in case Android delivers it via getInitialLink)
    appLinks.getInitialLink().then((uri) {
      if (uri != null) _handleIncomingLink(uri);
    });
  }

  void _handleIncomingLink(Uri uri) {
    if (uri.scheme != 'pariyojana') return;
    if (uri.host == 'oauth') {
      final router = ref.read(routerProvider);
      final query = uri.query.isNotEmpty ? '?${uri.query}' : '';
      router.go('/oauth/callback$query');
      return;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _linkSub?.cancel();
    super.dispose();
  }

  Future<T> _safe<T>(Future<T> Function() op, T fallback) async {
    try {
      return await op().timeout(const Duration(seconds: 3));
    } catch (_) {
      return fallback;
    }
  }

  Future<void> _triggerNotificationScheduling(WidgetRef ref, {bool force = false}) async {
    final last = _lastScheduleAt;
    if (!force && last != null && DateTime.now().difference(last) < const Duration(minutes: 5)) return;
    _lastScheduleAt = DateTime.now();
    try {
      final storage = ref.read(secureStorageProvider);
      final username = await _safe(() async => await storage.getUsername() ?? 'User', 'User');

      // DB is locked/unavailable before PIN — check databaseProvider before querying repositories
      final isUnlocked = ref.read(databaseProvider) != null;
      final activeProjectNames = isUnlocked
          ? await _safe(() async {
              final projects = await ref.read(projectRepositoryProvider).watchProjects().first;
              return projects.map((p) => p.name).toList();
            }, <String>[])
          : <String>[];
      final hasUnpublishedPapers = isUnlocked
          ? await _safe(() async {
              final papers = await ref.read(researchRepositoryProvider).watchPapers().first;
              return papers.any((p) => p.status.toLowerCase() != 'published');
            }, false)
          : false;
      final hasActiveJobs = isUnlocked
          ? await _safe(() async {
              final jobs = await ref.read(jobRepositoryProvider).watchApplications().first;
              return jobs.isNotEmpty;
            }, false)
          : false;

      final notificationService = ref.read(notificationServiceProvider);
      final agentGateway = ref.read(agentGatewayProvider);

      final startHour = await storage.getNotificationStartHour();
      final endHour = await storage.getNotificationEndHour();
      final dailyFrequency = await storage.getNotificationDailyFrequency();
      final exactHour = await storage.getNotificationExactHour();
      final exactMinute = await storage.getNotificationExactMinute();

      // Request runtime notification permission (Android 13+ requires this)
      await notificationService.requestPermissions();

      await notificationService.refreshDailySchedules(
        username: username,
        activeProjectNames: activeProjectNames,
        hasUnpublishedPapers: hasUnpublishedPapers,
        hasActiveJobs: hasActiveJobs,
        startHour: dailyFrequency == 1 ? exactHour : startHour,
        endHour: endHour,
        dailyFrequency: dailyFrequency,
        exactMinute: exactMinute,
        agentGateway: agentGateway,
      );
    } catch (e) {
      debugPrint('Failed to schedule daily notifications: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(authServiceProvider, (previous, next) {
      if (next == AuthStatus.unlocked) {
        _triggerNotificationScheduling(ref, force: true);
        // Check GitHub releases for update notification
        ref.read(updateCheckerServiceProvider).checkForUpdate();
        // Check Play Store for inline (half-sheet) update — the Kotlin side
        // uses AppUpdateManager; falls back silently if not on Play Store.
        ref.read(playInlineInstallProvider.notifier).checkForUpdate();
      }
    });

    final router = ref.watch(routerProvider);
    final accent = ref.watch(themeAccentProvider);
    final themeMode = ref.watch(appThemeModeProvider);
    final currentFont = ref.watch(appFontProvider);
    
    return MaterialApp.router(
      title: 'Pariyojana',
      debugShowCheckedModeBanner: false,
      themeMode: themeMode,
      theme: VelvetTheme.getTheme(accent, font: currentFont),
      darkTheme: VelvetTheme.getDarkTheme(accent, font: currentFont),
      routerConfig: router,
      builder: (context, child) {
        final mediaQuery = MediaQuery.of(context);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          CrashlyticsService.instance.recordTechnicalContext(
            textScaleFactor: mediaQuery.textScaler.scale(1.0),
            screenSize: mediaQuery.size,
            brightness: Theme.of(context).brightness,
            orientation: mediaQuery.orientation,
            devicePixelRatio: mediaQuery.devicePixelRatio,
          );
        });
        final isDark = Theme.of(context).brightness == Brightness.dark;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: isDark
              ? const SystemUiOverlayStyle(
                  statusBarColor: Colors.black,
                  statusBarIconBrightness: Brightness.light,
                  systemNavigationBarColor: Colors.black,
                  systemNavigationBarIconBrightness: Brightness.light,
                )
              : const SystemUiOverlayStyle(
                  statusBarColor: Colors.transparent,
                  statusBarIconBrightness: Brightness.dark,
                  systemNavigationBarColor: VelvetColors.cream,
                  systemNavigationBarIconBrightness: Brightness.dark,
                ),
          child: MediaQuery(
            data: mediaQuery.copyWith(
              textScaler: mediaQuery.textScaler.clamp(
                minScaleFactor: 0.85,
                maxScaleFactor: 1.15,
              ),
            ),
            child: TickerMode(
              enabled: _isAppActive && !mediaQuery.disableAnimations,
              child: Stack(
                children: [
                  child ?? const SizedBox.shrink(),
                  const FpsOverlayBadge(),
                  // Play Store: shows a green bar when a flexible update is
                  // downloaded and waiting to be applied (tap → restart + install)
                  const Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: PlayUpdateReadyBanner(),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
