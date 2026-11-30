import 'dart:async';
import 'package:logger/logger.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

import '../../../core/notifications/notification_service.dart';
import 'streak_repository.dart';

/// Streak Emergency Mode -- fires Glyph urgency + fullScreenIntent notification
/// when the user's streak is at risk and it is within the last 2h before midnight.
///
/// WorkManager task name: 'streak_emergency_check'
/// Pref key: 'streak_emergency_enabled' (default: true)
///
/// Escalation:
///   22:00 -> first warning (2h before midnight)
///   23:30 -> final alert (30min before midnight)
class StreakEmergencyService {
  static final _log = Logger();

  static const _taskName    = 'streak_emergency_check';
  static const _taskTag     = 'streak_emergency';
  static const _prefEnabled = 'streak_emergency_enabled';

  static const _notifIdFirst = 8001;
  static const _notifIdFinal = 8002;

  // -- Registration ------------------------------------------------------------

  /// Call once at app start (from main.dart _runBackgroundInit).
  /// Registers a periodic WorkManager task that runs every 30 min.
  static Future<void> register() async {
    final prefs   = await SharedPreferences.getInstance();
    final enabled = prefs.getBool(_prefEnabled) ?? true;
    if (!enabled) {
      _log.i('[StreakEmergency] disabled -- skipping registration');
      return;
    }
    try {
      await Workmanager().registerPeriodicTask(
        _taskName,
        _taskName,
        tag:                _taskTag,
        frequency:          const Duration(minutes: 30),
        constraints:        Constraints(networkType: NetworkType.not_required),
        existingWorkPolicy: ExistingWorkPolicy.keep,
      );
      _log.i('[StreakEmergency] periodic task registered');
    } catch (e) {
      _log.w('[StreakEmergency] register failed: $e');
    }
  }

  /// Cancel the periodic task (called when user disables the feature).
  static Future<void> cancel() async {
    try {
      await Workmanager().cancelByTag(_taskTag);
      _log.i('[StreakEmergency] task cancelled');
    } catch (e) {
      _log.w('[StreakEmergency] cancel failed: $e');
    }
  }

  // -- Logic (called from WorkManager callback in main.dart) -------------------

  /// Run inside WorkManager callbackDispatcher.
  /// Returns immediately (no-op) if conditions not met.
  static Future<void> checkAndFire() async {
    try {
      final prefs   = await SharedPreferences.getInstance();
      final enabled = prefs.getBool(_prefEnabled) ?? true;
      if (!enabled) return;
      final master  = prefs.getBool('notifications_master_enabled') ?? true;
      if (!master) return;

      final repo     = StreakRepository();
      final snapshot = await repo.readSnapshot();

      // Only fire if streak is active AND at risk (not completed today, no freeze)
      if (snapshot.currentDays == 0 || !snapshot.isAtRisk) return;

      final now      = DateTime.now();
      final midnight = DateTime(now.year, now.month, now.day, 23, 59, 59);
      final minsLeft = midnight.difference(now).inMinutes;

      if (minsLeft > 120) return; // more than 2h left -- not urgent yet

      final isFinalAlert = minsLeft <= 30;
      final notifId      = isFinalAlert ? _notifIdFinal : _notifIdFirst;
      final title        = isFinalAlert
          ? '${minsLeft}min left! Save your ${snapshot.currentDays}-day streak!'
          : 'Your ${snapshot.currentDays}-day streak is at risk!';
      const body = 'Log even one quick idea now. Don\'t break the chain.';

      final ns = NotificationService();
      await ns.initialize();
      await ns.showNotification(
        id:       notifId,
        title:    title,
        body:     body,
        category: NotifCategory.streak,
      );
      _log.i('[StreakEmergency] fired -- minsLeft=$minsLeft isFinal=$isFinalAlert');
    } catch (e) {
      _log.w('[StreakEmergency] checkAndFire error: $e');
    }
  }

  // -- Test helper (for Settings debug panel) ----------------------------------

  /// Force-fires the first-warning notification immediately for testing.
  static Future<void> testFire() async {
    try {
      final ns = NotificationService();
      await ns.initialize();
      await ns.showNotification(
        id:       _notifIdFirst,
        title:    '[TEST] Streak Emergency -- First Warning',
        body:     'This is a test. Your real streak is safe.',
        category: NotifCategory.streak,
      );
    } catch (e) {
      _log.w('[StreakEmergency] testFire failed: $e');
    }
  }
}
