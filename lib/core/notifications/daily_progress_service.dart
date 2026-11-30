import 'dart:async';
import 'package:flutter/services.dart';
import 'package:logger/logger.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'notification_service.dart';
import '../database/database.dart';
import '../security/secure_storage_service.dart';

/// Collects end-of-day productivity metrics and fires an Airlearn-style
/// urgency notification + Nothing Phone Glyph progress update.
///
/// Tracks three signals:
/// - Streak risk (app not opened today)          → 40 % weight
/// - Task completion (done vs due today)          → 40 % weight
/// - Idea quota (captured today vs daily goal)    → 20 % weight
class DailyProgressService {
  static final _log = Logger();

  // Shared-preference key written by the main app on each foreground session.
  static const String _lastOpenKey = 'pariyojana_last_foreground_date';

  // ── Public entry-point ───────────────────────────────────────────────────

  /// Evaluate today's progress and fire a notification + glyph update if
  /// goals are not yet fully met.
  ///
  /// [hexKey]         – SQLCipher hex key (from SecureStorageService)
  /// [dailyIdeaQuota] – user's configured daily idea goal (default 2)
  /// [triggerHour]    – hour at which this runs (for message copy, e.g. 20)
  /// [existingDb]     – optional already-opened VelvetDatabase to avoid opening
  ///                    a redundant second connection / lock contention.
  static Future<void> evaluate({
    required String hexKey,
    int dailyIdeaQuota = 2,
    int triggerHour = 20,
    VelvetDatabase? existingDb,
  }) async {
    try {
      final metrics = await _collectMetrics(
        hexKey: hexKey,
        dailyIdeaQuota: dailyIdeaQuota,
        existingDb: existingDb,
      );

      final progress = _computeProgress(metrics);

      _log.i('[DailyProgress] progress=$progress% metrics=$metrics');

      // Always update the glyph (even at 100% — lights it fully)
      await GlyphChannel.setProgress(progress);

      // Only fire notification if something is incomplete
      if (progress < 100) {
        final notif = NotificationService();
        await notif.initialize();
        await notif.showDailyProgressNotification(
          progress: progress,
          metrics: metrics,
          triggerHour: triggerHour,
        );
      }
    } catch (e) {
      _log.w('[DailyProgress] evaluate failed: $e');
    }
  }

  // ── Metric collection ────────────────────────────────────────────────────

  static Future<DailyProgressMetrics> _collectMetrics({
    required String hexKey,
    required int dailyIdeaQuota,
    VelvetDatabase? existingDb,
  }) async {
    final bool shouldClose = existingDb == null;
    final db = existingDb ?? VelvetDatabase(openConnection(hexKey));
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);

    try {
      // 1. Streak risk: was the app opened today?
      final secureStorage = SecureStorageService();
      final lastOpenRaw = await secureStorage.readSetting(_lastOpenKey);
      bool streakAtRisk = true;
      if (lastOpenRaw != null) {
        try {
          final lastOpen = DateTime.parse(lastOpenRaw);
          streakAtRisk = lastOpen.isBefore(todayStart);
        } catch (_) {}
      }

      // 2. Task/project overdue count
      final projects = await db.select(db.projects).get();
      int overdueCount = 0;
      for (final p in projects) {
        if (p.status == 'Active') {
          final checkTime = p.lastSyncedAt ?? p.createdAt;
          if (now.difference(checkTime).inDays >= 3) overdueCount++;
        }
      }
      final totalActive = projects.where((p) => p.status == 'Active').length;

      // 3. Ideas captured today
      final ideas = await db.select(db.ideas).get();
      final ideasToday = ideas.where((i) => i.createdAt.isAfter(todayStart)).length;

      return DailyProgressMetrics(
        streakAtRisk: streakAtRisk,
        overdueTaskCount: overdueCount,
        totalActiveTasks: totalActive,
        ideasCapturedToday: ideasToday,
        dailyIdeaQuota: dailyIdeaQuota,
      );
    } finally {
      if (shouldClose) {
        await db.close();
      }
    }
  }

  // ── Progress calculation ──────────────────────────────────────────────────

  /// Returns 0–100 as a weighted composite:
  ///   streakRisk  40 %
  ///   taskScore   40 %
  ///   ideaScore   20 %
  static int _computeProgress(DailyProgressMetrics m) {
    // Streak score: 100 if app opened today, 0 if not
    final streakScore = m.streakAtRisk ? 0 : 100;

    // Task score: (total - overdue) / total  (clamped to 100)
    final taskScore = m.totalActiveTasks == 0
        ? 100
        : (((m.totalActiveTasks - m.overdueTaskCount) / m.totalActiveTasks) * 100)
            .clamp(0, 100)
            .round();

    // Idea score: captured / quota  (clamped to 100)
    final ideaScore = m.dailyIdeaQuota == 0
        ? 100
        : ((m.ideasCapturedToday / m.dailyIdeaQuota) * 100).clamp(0, 100).round();

    final weighted =
        (streakScore * 0.40) + (taskScore * 0.40) + (ideaScore * 0.20);
    return weighted.round().clamp(0, 100);
  }
}

// ── Metrics data class ───────────────────────────────────────────────────────

class DailyProgressMetrics {
  final bool streakAtRisk;
  final int overdueTaskCount;
  final int totalActiveTasks;
  final int ideasCapturedToday;
  final int dailyIdeaQuota;

  const DailyProgressMetrics({
    required this.streakAtRisk,
    required this.overdueTaskCount,
    required this.totalActiveTasks,
    required this.ideasCapturedToday,
    required this.dailyIdeaQuota,
  });

  @override
  String toString() => 'DailyProgressMetrics('
      'streakAtRisk=$streakAtRisk, '
      'overdueTaskCount=$overdueTaskCount/$totalActiveTasks, '
      'ideasToday=$ideasCapturedToday/$dailyIdeaQuota)';
}

class GlyphChannel {
  static const _channel = MethodChannel('pariyojana/glyph');

  /// Returns true if the device is a genuine Nothing Phone running Android 13+.
  static Future<bool> isNothingPhone() async {
    try {
      final res = await _channel.invokeMethod<bool>('isNothingPhone');
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Sets the glyph progress LEDs to [percent] (0–100).
  /// Silently ignored on non-Nothing hardware or if turned off in settings.
  static Future<void> setProgress(int percent) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final master = prefs.getBool('nothing_glyph_master_enabled') ?? true;
      final progress = prefs.getBool('nothing_glyph_progress_enabled') ?? true;
      if (!master || !progress) return;

      await _channel.invokeMethod('setProgress', {'percent': percent.clamp(0, 100)});
    } on MissingPluginException {
      // Channel not registered — non-Nothing device or debug host.
    } catch (_) {
      // Graceful no-op on any hardware/SDK error.
    }
  }

  /// Triggers a streak-urgency pulse animation on the glyphs.
  static Future<void> pulseUrgency() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final master = prefs.getBool('nothing_glyph_master_enabled') ?? true;
      final urgency = prefs.getBool('nothing_glyph_urgency_enabled') ?? true;
      if (!master || !urgency) return;

      await _channel.invokeMethod('pulseUrgency');
    } catch (_) {}
  }

  /// Turns off all glyph lights.
  static Future<void> clear() async {
    try {
      await _channel.invokeMethod('clear');
    } catch (_) {}
  }

  /// Alias for clear.
  static Future<void> turnOff() => clear();

  // ── Delivery-app style glyph progress ────────────────────────────────────
  // Mirrors how Zomato/Swiggy use Nothing's displayProgress() API:
  // 1. showDeliveryProgress() — start glyph at [percent] (0-100), LEDs fill
  //    proportionally as a live progress bar. Persists until stopped.
  // 2. updateDeliveryProgress() — update the level while notification is active.
  // 3. stopDeliveryProgress() — clear glyph when notification is dismissed.
  //
  // All methods silently no-op on non-Nothing hardware and if master pref is off.

  /// Starts a delivery-style glyph progress bar session.
  ///
  /// [percent] 0–100: how full the LED bar appears (0 = empty, 100 = full glow).
  /// [respectPref] if true, checks 'nothing_glyph_notif_enabled' pref first.
  static Future<void> showDeliveryProgress(int percent, {bool respectPref = true}) async {
    try {
      if (respectPref) {
        final prefs = await SharedPreferences.getInstance();
        final master = prefs.getBool('nothing_glyph_master_enabled') ?? true;
        final notifGlyph = prefs.getBool('nothing_glyph_notif_enabled') ?? true;
        if (!master || !notifGlyph) return;
      }
      await _channel.invokeMethod('showDeliveryProgress', {'percent': percent.clamp(0, 100)});
    } on MissingPluginException {
      // Non-Nothing device or debug host — silent no-op.
    } catch (_) {}
  }

  /// Updates the glyph progress level during an active delivery session.
  /// Has no effect if [showDeliveryProgress] was not previously called.
  static Future<void> updateDeliveryProgress(int percent) async {
    try {
      await _channel.invokeMethod('updateDeliveryProgress', {'percent': percent.clamp(0, 100)});
    } catch (_) {}
  }

  /// Ends the delivery-style glyph session and turns off all LEDs.
  /// Call this when the paired ongoing notification is dismissed.
  static Future<void> stopDeliveryProgress() async {
    try {
      await _channel.invokeMethod('stopDeliveryProgress');
    } catch (_) {}
  }

  // ── Pariyojana signature glyph ────────────────────────────────────────────

  /// Plays Pariyojana's unique glyph identity pattern.
  ///
  /// A slow 3-cycle cascade (period 900 ms, interval 30 ms) — feels like a
  /// calm heartbeat, not an urgent flash. Plays at night after the delivery-
  /// progress window closes. Also used as the app's ambient "I'm here" signal.
  static Future<void> signaturePattern() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final master = prefs.getBool('nothing_glyph_master_enabled') ?? true;
      if (!master) return;
      await _channel.invokeMethod('signaturePattern');
    } on MissingPluginException {
      // Non-Nothing device — silent no-op.
    } catch (_) {}
  }

  // ── Developer test mode ───────────────────────────────────────────────────

  /// Fires a named glyph effect immediately, bypassing all user prefs.
  ///
  /// For use in the Developer Settings panel only.
  /// [effect] is one of: 'pulse', 'progress25', 'progress50', 'progress75',
  ///   'progress100', 'signature', 'deliveryProgress', 'clear'
  static Future<void> testEffect(String effect) async {
    try {
      switch (effect) {
        case 'pulse':
          await _channel.invokeMethod('pulseUrgency');
        case 'progress25':
          await _channel.invokeMethod('showDeliveryProgress', {'percent': 25});
        case 'progress50':
          await _channel.invokeMethod('showDeliveryProgress', {'percent': 50});
        case 'progress75':
          await _channel.invokeMethod('showDeliveryProgress', {'percent': 75});
        case 'progress100':
          await _channel.invokeMethod('showDeliveryProgress', {'percent': 100});
        case 'signature':
          await _channel.invokeMethod('signaturePattern');
        case 'deliveryProgress':
          await _channel.invokeMethod('showDeliveryProgress', {'percent': 80});
        case 'clear':
          await _channel.invokeMethod('stopDeliveryProgress');
        default:
          await _channel.invokeMethod(effect);
      }
    } catch (_) {}
  }

  // ── Notification glyph: Pulse ↔ Signature alternating ────────────────────
  // On every notification, alternates between pulseUrgency and signaturePattern.
  // Tracks which one fired last via SharedPrefs key 'glyph_last_was_pulse'.
  // Always force-clears after exactly 5 seconds and closes the session so
  // LEDs cannot stay on.

  static const _lastWasPulseKey = 'glyph_last_was_pulse';

  /// Plays Pulse or Signature (alternating), then force-clears after 5 seconds.
  /// Call this from notification_service.dart — it handles everything internally.
  static Future<void> playNotificationGlyph() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final master = prefs.getBool('nothing_glyph_master_enabled') ?? true;
      if (!master) return;

      final lastWasPulse = prefs.getBool(_lastWasPulseKey) ?? false;
      // Toggle: if last was pulse → do signature, else → do pulse
      final usePulse = !lastWasPulse;
      await prefs.setBool(_lastWasPulseKey, usePulse);

      if (usePulse) {
        await _channel.invokeMethod('pulseUrgency');
      } else {
        await _channel.invokeMethod('signaturePattern');
      }

      // Hard 5-second limit then force off regardless
      await Future.delayed(const Duration(seconds: 5));
    } catch (_) {
      // Pattern failed — still fall through to clear
    } finally {
      // Force-kill: turnOff + closeSession via the 'clear' handler
      await clear();
    }
  }
}
