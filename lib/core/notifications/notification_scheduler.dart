import 'package:logger/logger.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'notification_service.dart';
import 'digest_notification_service.dart';
import '../../features/streak/data/streak_emergency_service.dart';

/// NotificationScheduler -- Thin facade over [NotificationService].
///
/// ROOT CAUSE OF NOTIFICATION FAILURE (now fixed):
/// The previous implementation maintained its own FlutterLocalNotificationsPlugin
/// instance using channel ID 'pariyojana_reminders' which was NEVER registered
/// in NotificationService.initialize().
///
/// Android 8+ SILENTLY DROPS all notifications sent to unregistered channels.
/// This is why zero notifications were arriving on the device.
///
/// This rewrite delegates entirely to NotificationService, which owns the
/// authoritative properly-registered channels (pariyojana_scheduled_v5,
/// pariyojana_alerts_v6, etc.), ensuring all alarms actually fire.
class NotificationScheduler {
  static final _log = Logger();

  static const int _dailyReminderNotifId = 1001;
  static const int _staleProjectNotifId  = 1002;

  static const _prefHour   = 'pariyojana_notif_exact_hour';
  static const _prefMinute = 'pariyojana_notif_exact_minute';

  /// Called once at app start (from main.dart _runBackgroundInit).
  static Future<void> init() async {
    try {
      final prefs  = await SharedPreferences.getInstance();
      final masterEnabled = prefs.getBool('notifications_master_enabled') ?? true;
      if (!masterEnabled) {
        _log.i('[NotificationScheduler] Master notifications disabled, skipping init.');
        return;
      }
      final hour   = prefs.getInt(_prefHour)   ?? 9;
      final minute = prefs.getInt(_prefMinute) ?? 0;
      await reschedule(hour: hour, minute: minute);

      // Phase 2: arm digest + streak emergency
      await DigestNotificationService.schedule();
      await StreakEmergencyService.register();

      _log.i('[NotificationScheduler] init complete');
    } catch (e) {
      _log.w('[NotificationScheduler] init failed: $e');
    }
  }

  /// Reschedule the daily reminder at [hour]:[minute] (24-hour, local time).
  ///
  /// Delegates to NotificationService.scheduleDailyNotification which uses
  /// the properly-registered pariyojana_scheduled_v5 channel.
  static Future<void> reschedule({int hour = 9, int minute = 0}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final masterEnabled = prefs.getBool('notifications_master_enabled') ?? true;
      final ns = NotificationService();
      await ns.initialize(); // no-op when already initialised

      // Cancel any previous single-reminder slot before re-arming.
      await ns.cancelById(_dailyReminderNotifId);

      if (!masterEnabled) {
        _log.i('[NotificationScheduler] Master notifications disabled, cancelled slot.');
        return;
      }

      await ns.scheduleDailyNotification(
        id:     _dailyReminderNotifId,
        title:  "How's your day shaping up?",
        body:   'Check your ideas and projects — even 5 minutes helps.',
        hour:   hour,
        minute: minute,
      );

      _log.i('[NotificationScheduler] Rescheduled to ${hour.toString()}:${minute.toString().padLeft(2, '0')}');
    } catch (e) {
      _log.w('[NotificationScheduler] reschedule failed: $e');
    }
  }

  /// Cancel the daily reminder entirely.
  static Future<void> cancel() async {
    try {
      final ns = NotificationService();
      await ns.cancelById(_dailyReminderNotifId);
      _log.i('[NotificationScheduler] Daily reminder cancelled.');
    } catch (e) {
      _log.w('[NotificationScheduler] cancel failed: $e');
    }
  }

  /// Fire an immediate stale project alert using the main alerting channel.
  static Future<void> showStaleProjectAlert(String projectName) async {
    try {
      await NotificationService().showNotification(
        id:       _staleProjectNotifId,
        title:    '$projectName needs attention',
        body:     'No updates in 7 days. Tap to review.',
        category: NotifCategory.project,
      );
    } catch (e) {
      _log.w('[NotificationScheduler] showStaleProjectAlert failed: $e');
    }
  }
}
