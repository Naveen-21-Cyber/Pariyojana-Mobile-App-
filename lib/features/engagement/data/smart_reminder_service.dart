// lib/features/engagement/data/smart_reminder_service.dart
// PARIYOJANA — Smart Contextual Reminder Service
//
// 1 notification per day max. Priority waterfall (loss aversion first).
// Local-only. No server. No tracking. Uses flutter_local_notifications.
// Architecture: Clean Architecture — Data layer.

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

class SmartReminderService {
  static const _channelId = 'pariyojana_engagement';
  static const _channelName = 'PARIYOJANA Daily';
  static const _notifId = 42; // single daily slot
  static const _keyLastShown = 'reminder_last_shown_date';
  static const _keyStreak = 'streak_current_days';
  static const _keyLastActivity = 'streak_last_activity_date';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  /// Call once at app startup (after Firebase init).
  Future<void> init() async {
    tz.initializeTimeZones();
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    await _plugin.initialize(
      const InitializationSettings(android: android),
    );
    await _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(
          const AndroidNotificationChannel(
            _channelId,
            _channelName,
            description: 'Daily productivity nudge',
            importance: Importance.defaultImportance,
            playSound: true,
            enableVibration: true,
          ),
        );
  }

  /// Schedule today's reminder. Call on app open — idempotent if already set.
  Future<void> scheduleDailyReminder() async {
    final prefs = await SharedPreferences.getInstance();

    // Guard: only 1 per day
    final lastShown = prefs.getString(_keyLastShown);
    final today = _todayStr();
    if (lastShown == today) return;

    // Determine best message via priority waterfall
    final msg = await _pickMessage(prefs);
    if (msg == null) return; // nothing urgent

    // Fire at 7:30 PM local
    final tzRaw = await FlutterTimezone.getLocalTimezone();
    final tzName = tzRaw.toString();
    final location = tz.getLocation(tzName);
    final now = tz.TZDateTime.now(location);
    var scheduled = tz.TZDateTime(
      location,
      now.year,
      now.month,
      now.day,
      19, // 7 PM
      30,
    );
    // If 7:30 PM already passed today, skip — will reschedule tomorrow on next open
    if (scheduled.isBefore(now)) return;

    await _plugin.zonedSchedule(
      _notifId,
      'PARIYOJANA',
      msg,
      scheduled,
      NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          _channelName,
          icon: '@mipmap/ic_launcher',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
          styleInformation: BigTextStyleInformation(msg),
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
    );

    await prefs.setString(_keyLastShown, today);
  }

  /// Cancel pending reminder (e.g. user opens app before 7:30 PM).
  Future<void> cancelToday() => _plugin.cancel(_notifId);

  // ── Priority waterfall ──────────────────────────────────────────────────

  /// Returns the highest-priority message, or null if no trigger applies.
  Future<String?> _pickMessage(SharedPreferences p) async {
    // 1. Streak dying tonight (reptilian — loss aversion)
    final streak = p.getInt(_keyStreak) ?? 0;
    final lastActivity = p.getString(_keyLastActivity);
    if (streak > 0 && lastActivity != null) {
      final last = DateTime.tryParse(lastActivity);
      if (last != null) {
        final daysSince = DateTime.now()
            .difference(DateTime(last.year, last.month, last.day))
            .inDays;
        if (daysSince >= 1) {
          return'Your $streak-day Diya streak dies tonight. Open PARIYOJANA to keep it alive.';
        }
      }
    }

    // 2. Slot machine spin available (curiosity)
    final lastSpin = p.getString('slot_last_spin_date');
    if (lastSpin != null) {
      final last = DateTime.tryParse(lastSpin);
      if (last != null) {
        final today = DateTime.now();
        final sameDay = last.year == today.year &&
            last.month == today.month &&
            last.day == today.day;
        if (!sameDay) {
          return'Your daily idea spin is ready. What will the reels land on today?';
        }
      }
    } else {
      // Never spun — first-time nudge
      return'Spin the Idea Slot Machine for today\'s creative prompt. 1 spin per day.';
    }

    // 3. Sprint invite (micro-commitment)
    final sprintDate = p.getString('sprint_last_date');
    final today = DateTime.now();
    bool sprintedToday = false;
    if (sprintDate != null) {
      final last = DateTime.tryParse(sprintDate);
      if (last != null) {
        sprintedToday = last.year == today.year &&
            last.month == today.month &&
            last.day == today.day;
      }
    }
    if (!sprintedToday) {
      return'⏱ 5 minutes. One focused sprint. That\'s all it takes to move something forward.';
    }

    // 4. Gentle re-engagement (if no activity in 3+ days)
    if (lastActivity != null) {
      final last = DateTime.tryParse(lastActivity);
      if (last != null) {
        final days = today
            .difference(DateTime(last.year, last.month, last.day))
            .inDays;
        if (days >= 3) {
          return'It\'s been $days days. Your ideas are waiting. Come back for 5 minutes.';
        }
      }
    }

    return null; // nothing urgent today
  }

  static String _todayStr() {
    final n = DateTime.now();
    return '${n.year}-${n.month.toString().padLeft(2,'0')}-${n.day.toString().padLeft(2,'0')}';
  }
}

