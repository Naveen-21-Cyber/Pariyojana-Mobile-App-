import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqlite3/open.dart';
import 'package:sqlcipher_flutter_libs/sqlcipher_flutter_libs.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'app.dart';
import 'core/providers/feature_toggles_provider.dart';
import 'core/notifications/notification_service.dart';
import 'core/background/background_service.dart';
import 'core/haptics/haptic_service.dart';
import 'package:velvet/core/sounds/sound_service.dart';
import 'core/profile/user_profile_provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'core/home_widget/home_widget_service.dart';
import 'core/notifications/notification_scheduler.dart';
import 'core/security/secure_storage_service.dart';
import 'core/security/auth_service.dart';
import 'core/theme/velvet_colors.dart';
import 'core/theme/font_provider.dart';
import 'core/display/display_mode_service.dart';
import 'core/security/talsec_rasp_service.dart';
import 'core/rewards/pre_register_reward_service.dart';
import 'core/security/security_sanitizer.dart';
import 'core/diagnostics/crashlytics_service.dart';
import 'core/diagnostics/crashlytics_provider_observer.dart';
import 'core/services/system_integration_service.dart';

// Manual FirebaseOptions -- avoids the google-services Gradle plugin which
// injects play-services-measurement (Google AD_ID) into the binary.
const _firebaseOptions = FirebaseOptions(
  apiKey: 'AIzaSyApVh-ZCts3rnwTfqs_3c1ml1gzYzQL1fg',
  appId: '1:962236967041:android:2b640bea15f777d1920580',
  messagingSenderId: '962236967041',
  projectId: 'pariyojana-5d93c',
  storageBucket: 'pariyojana-5d93c.firebasestorage.app',
);

void main() async {
  // Flutter bindings initialized synchronously in root zone to prevent Zone mismatch crashes (Crashlytics #b7270e5289)
  WidgetsFlutterBinding.ensureInitialized();

  GoogleFonts.config.allowRuntimeFetching = true;

  // 1-4. Run Firebase + Crashlytics setup, dotenv, SQLCipher override, UI chrome,
  // and SharedPreferences in parallel so cold boot reaches biometrics fast.
  try {
    open.overrideFor(OperatingSystem.android, openCipherOnAndroid);
  } catch (e) {
    debugPrint('Failed to override SQLite for SQLCipher: $e');
  }

  late final SharedPreferences sharedPreferences;
  await Future.wait([
    () async {
      try {
        await Firebase.initializeApp(options: _firebaseOptions);

        // Pass fatal Flutter framework errors to Crashlytics.
        FlutterError.onError = (details) {
          FlutterError.dumpErrorToConsole(details);
          if (CrashlyticsService.isBenignFontNetworkError(details.exception)) {
            debugPrint('Handled font network warning gracefully: ${details.exception}');
            return;
          }
          try {
            // Incident Triage & Telemetry Redaction (NIST SP 800-61 / OWASP M9):
            // Redact credentials, API keys, tokens, or PII before sending error reports
            final cleanMsg = SecuritySanitizer.sanitizeErrorMessage(details.exception);
            final sanitizedDetails = FlutterErrorDetails(
              exception: Exception(cleanMsg),
              stack: details.stack,
              library: details.library,
              context: details.context,
              informationCollector: details.informationCollector,
              silent: details.silent,
            );
            FirebaseCrashlytics.instance.recordFlutterFatalError(sanitizedDetails);
          } catch (_) {}
        };

        // Pass uncaught async/platform errors to Crashlytics.
        PlatformDispatcher.instance.onError = (error, stack) {
          if (CrashlyticsService.isBenignFontNetworkError(error)) {
            debugPrint('Handled font background network error: $error');
            return true;
          }
          try {
            final sanitizedError = SecuritySanitizer.sanitizeErrorMessage(error);
            FirebaseCrashlytics.instance.recordError(sanitizedError, stack, fatal: true);
          } catch (_) {}
          return true;
        };
      } catch (e) {
        debugPrint('Firebase init error: $e');
      }
    }(),
    () async {
      try {
        await dotenv.load(fileName: '.env');
      } catch (e) {
        debugPrint('Failed to load dotenv: $e');
      }
    }(),
    () async {
      try {
        await SystemChrome.setPreferredOrientations([
          DeviceOrientation.portraitUp,
          DeviceOrientation.portraitDown,
        ]);
      } catch (e) {
        debugPrint('[BOOT] Failed to set preferred orientations: $e');
      }
    }(),
    () async {
      try {
        await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      } catch (e) {
        debugPrint('[BOOT] Failed to set edge-to-edge system UI mode: $e');
      }
    }(),
    () async {
      sharedPreferences = await SharedPreferences.getInstance();
    }(),
  ]);

  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(sharedPreferences),
    ],
    observers: const [
      CrashlyticsProviderObserver(),
    ],
  );

  // Kick off auth check & visual prefs (SharedPreferences-backed) before runApp().
  // Profile & reward services warm in background so Keystore I/O never stalls biometrics.
  final authNotifier = container.read(authServiceProvider.notifier);
  await Future.wait([
    authNotifier.pinStatusReady.timeout(const Duration(milliseconds: 600), onTimeout: () {}),
    container.read(themeAccentProvider.notifier).load().timeout(const Duration(milliseconds: 500), onTimeout: () {}),
    container.read(appFontProvider.notifier).loadFont().timeout(const Duration(milliseconds: 500), onTimeout: () {}),
    container.read(appThemeModeProvider.notifier).load().timeout(const Duration(milliseconds: 500), onTimeout: () {}),
  ]);

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const VelvetApp(),
    ),
  );

  unawaited(_runBackgroundInit(container));
}


/// Heavy services that are NOT needed before the first frame renders.
/// Run in parallel — they are all independent so there is no reason to await
/// them sequentially. Each is wrapped in its own try/catch so one failure
/// never blocks the others.
Future<void> _runBackgroundInit(ProviderContainer container) async {
  // Yield past splash/biometric prompt window so Android BiometricPrompt opens immediately.
  await Future<void>.delayed(const Duration(milliseconds: 800));
  unawaited(container.read(userProfileProvider.notifier).loadFromStorage().catchError((_) {}));
  unawaited(PreRegisterRewardService.init().catchError((_) {}));

  // Re-confirm highest refresh rate once the FlutterView surface is mounted.
  try { await DisplayModeService.applyHighestRefreshRate(); } catch (_) {}

  // ── Step 1: Initialize NotificationService FIRST (sequential, not parallel)
  // NotificationScheduler.init() DEPENDS on NotificationService being ready.
  // Running them concurrently caused a race where the scheduler called
  // scheduleDailyNotification before channels were registered.
  try {
    final ns = NotificationService();
    await ns.initialize();
    if (container.read(authServiceProvider) == AuthStatus.unlocked) {
      await ns.requestPermissions();
    }
  } catch (_) {}

  // ── Step 2: Schedule daily notifications using saved user preferences.
  // CRITICAL: refreshDailySchedules was NEVER called at startup — only on
  // settings changes. This meant zero notifications after fresh install/reboot.
  try {
    final prefs = await SharedPreferences.getInstance();
    final secureStorage = SecureStorageService();
    final ns = NotificationService();
    final username = await secureStorage.getUsername() ?? 'Explorer';
    final startHour = prefs.getInt('pariyojana_notif_start_hour') ?? 9;
    final endHour = prefs.getInt('pariyojana_notif_end_hour') ?? 22;
    final freq = prefs.getInt('pariyojana_notif_daily_frequency') ?? 4;
    final exactHour = prefs.getInt('pariyojana_notif_exact_hour') ?? 9;
    final exactMinute = prefs.getInt('pariyojana_notif_exact_minute') ?? 0;
    await ns.refreshDailySchedules(
      username: username,
      activeProjectNames: const ['Pariyojana Workspace'],
      hasUnpublishedPapers: false,
      hasActiveJobs: false,
      startHour: freq == 1 ? exactHour : startHour,
      endHour: endHour,
      dailyFrequency: freq,
      exactMinute: exactMinute,
    );
  } catch (_) {}

  // ── Step 3: All remaining services in parallel (no notification dependencies)
  await Future.wait([
    Future(() async {
      try { await HapticService().initialize(); } catch (_) {}
    }),
    Future(() async {
      try { await SoundService().initialize(); } catch (_) {}
    }),
    Future(() async {
      try { await TalsecRaspService.initialize(); } catch (_) {}
    }),
    Future(() async {
      try {
        await BackgroundService.initialize();
        await BackgroundService.registerDailyMaintenance();
      } catch (_) {}
    }),
    Future(() async {
      try { await HomeWidgetService.init(); } catch (_) {}
    }),
    Future(() async {
      // NotificationScheduler.init() runs AFTER NotificationService is ready (Step 1).
      // Arms the single exact-time daily reminder slot.
      try { await NotificationScheduler.init(); } catch (_) {}
    }),
    Future(() async {
      // Phase 2: Ensure dynamic shortcuts are always active on Android launcher.
      try {
        final prefs = await SharedPreferences.getInstance();
        final streakDays = prefs.getInt('streak_current_days') ?? 0;
        await SystemIntegrationService.syncDynamicShortcuts(streakDays: streakDays);
      } catch (_) {}
    }),
  ], eagerError: false);
}
