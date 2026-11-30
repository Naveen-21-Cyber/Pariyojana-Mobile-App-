import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:logger/logger.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'notification_service.dart';

/// Smart Daily Digest Notification.
///
/// Fires once per day at a user-configurable time (default 08:00) via
/// [NotificationService.scheduleDailyNotification].
/// Content: BigTextStyle expandable summary of streak, pending ideas,
/// stale projects, and upcoming job deadlines.
///
/// Pref keys:
///   digest_enabled     bool  default true
///   digest_hour        int   default 8
///   digest_minute      int   default 0
///
/// Notification channel: uses existing 'pariyojana_scheduled_v5'
/// (registered by NotificationService.initialize()).
/// A dedicated 'pariyojana_digest' channel is registered separately
/// with DEFAULT importance (non-intrusive).
class DigestNotificationService {
  static final _log = Logger();

  static const _notifId    = 7001;
  static const _channelId  = 'pariyojana_digest';
  static const _prefEnabled = 'digest_enabled';
  static const _prefHour    = 'digest_hour';
  static const _prefMinute  = 'digest_minute';

  // -- Channel registration (called from NotificationService.initialize) -------

  /// Creates the pariyojana_digest channel if not already present.
  /// Call from NotificationService.initialize() android block.
  static Future<void> ensureChannel(
    AndroidFlutterLocalNotificationsPlugin androidPlugin,
  ) async {
    await androidPlugin.createNotificationChannel(
      const AndroidNotificationChannel(
        _channelId,
        'Daily Digest',
        description: 'Morning summary of streak, ideas, projects, and job follow-ups',
        importance: Importance.defaultImportance,
        playSound: false,
        enableVibration: false,
        showBadge: true,
      ),
    );
  }

  // -- Scheduling --------------------------------------------------------------

  /// Schedule (or reschedule) the daily digest.
  /// Safe to call every app launch -- idempotent.
  static Future<void> schedule({int? hour, int? minute}) async {
    final prefs   = await SharedPreferences.getInstance();
    final enabled = prefs.getBool(_prefEnabled) ?? true;
    if (!enabled) {
      await _cancel();
      return;
    }
    final h = hour   ?? prefs.getInt(_prefHour)   ?? 8;
    final m = minute ?? prefs.getInt(_prefMinute) ?? 0;

    // Persist user choice
    await prefs.setInt(_prefHour, h);
    await prefs.setInt(_prefMinute, m);

    final ns = NotificationService();
    await ns.initialize();
    await ns.cancelById(_notifId);

    await ns.scheduleDailyNotification(
      id:     _notifId,
      title:  _buildTitle(prefs),
      body:   _buildBody(prefs),
      hour:   h,
      minute: m,
    );
    _log.i('[DigestNotification] scheduled at ${h.toString().padLeft(2,'0')}:${m.toString().padLeft(2,'0')}');
  }

  static Future<void> _cancel() async {
    final ns = NotificationService();
    await ns.initialize();
    await ns.cancelById(_notifId);
    _log.i('[DigestNotification] cancelled');
  }

  // -- Content builders --------------------------------------------------------

  static String _buildTitle(SharedPreferences prefs) {
    final streakDays = prefs.getInt('streak_current_days') ?? 0;
    if (streakDays > 0) {
      return 'Your Day 48 recap. $streakDays-day streak active!';
    }
    return 'Good morning — here\'s your daily snapshot';
  }

  static String _buildBody(SharedPreferences prefs) {
    final parts = <String>[];

    final streakDays = prefs.getInt('streak_current_days') ?? 0;
    if (streakDays > 0) {
      final completed = prefs.getString('streak_last_activity_date');
      final today = _todayStr();
      if (completed == today) {
        parts.add('Streak: Day $streakDays logged');
      } else {
        parts.add('Streak: Day $streakDays -- log today to keep it!');
      }
    }

    final ideas = prefs.getInt('digest_pending_ideas') ?? 0;
    if (ideas > 0) parts.add('$ideas unresolved ideas');

    final stale = prefs.getInt('digest_stale_projects') ?? 0;
    if (stale > 0) parts.add('$stale stale projects');

    final jobs = prefs.getInt('digest_upcoming_jobs') ?? 0;
    if (jobs > 0) parts.add('$jobs job follow-ups due');

    if (parts.isEmpty) return 'All clear. Tap to check your workspace.';
    return parts.join(' · ');
  }

  static String _todayStr() {
    final n = DateTime.now();
    return '${n.year.toString().padLeft(4,'0')}-'
        '${n.month.toString().padLeft(2,'0')}-'
        '${n.day.toString().padLeft(2,'0')}';
  }

  // -- Digest counter updaters (call from feature repos as data changes) -------

  /// Call after each idea CRUD op.
  static Future<void> updatePendingIdeas(int count) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('digest_pending_ideas', count);
  }

  /// Call after project sync.
  static Future<void> updateStaleProjects(int count) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('digest_stale_projects', count);
  }

  /// Call after job sync.
  static Future<void> updateUpcomingJobs(int count) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('digest_upcoming_jobs', count);
  }

  // -- Preferences passthrough -------------------------------------------------

  static Future<int> getHour()   async => (await SharedPreferences.getInstance()).getInt(_prefHour)   ?? 8;
  static Future<int> getMinute() async => (await SharedPreferences.getInstance()).getInt(_prefMinute) ?? 0;
  static Future<bool> isEnabled() async => (await SharedPreferences.getInstance()).getBool(_prefEnabled) ?? true;

  static Future<void> setEnabled(bool v) async {
    await (await SharedPreferences.getInstance()).setBool(_prefEnabled, v);
    if (v) {
      await schedule();
    } else {
      await _cancel();
    }
  }
}
