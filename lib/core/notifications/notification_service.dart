import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:math';
import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:logger/logger.dart';

import 'package:audioplayers/audioplayers.dart';
import 'daily_progress_service.dart';
import 'digest_notification_service.dart';
import 'lockscreen_privacy_service.dart';
import 'snooze_notification_handler.dart';
import 'package:permission_handler/permission_handler.dart';
import 'notification_logger.dart';

final notificationServiceProvider = Provider<NotificationService>((ref) {
  final service = NotificationService();
  service.initialize();
  return service;
});

// ─── Background notification action handler (top-level, required by plugin) ──
@pragma('vm:entry-point')
Future<void> _onBackgroundAction(NotificationResponse response) async {
  if (response.actionId == 'action_turn_off_glyph') {
    try {
      await GlyphChannel.clear();
    } catch (_) {}
  }
}

// ─── Notification Category ────────────────────────────────────────────────────
enum NotifCategory { idea, project, research, job, streak, system }

// ─── Personalized Message Pool ───────────────────────────────────────────────

/// Returns a time-aware, category-aware set of message pools.
/// No cloud, no AI — purely local string crafting with user's actual data.
class PersonalizedPool {
  static final _random = Random();
  static const _morningGreetings = ['Good morning', 'Rise and shine', 'Morning focus', 'Morning Glow'];
  static const _afternoonGreetings = ['Good afternoon', 'Afternoon check-in', 'Midday focus', 'Afternoon Glow'];
  static const _eveningGreetings = ['Good evening', 'Evening check-in', 'Before you wind down', 'Evening Glow'];
  static const _nightGreetings   = ['Late night focus', 'Still at it?', 'Night owl alert', 'Night Glow'];

  static String _greeting([int? targetHour]) {
    final h = targetHour ?? DateTime.now().hour;
    if (h >= 5 && h < 12) return _morningGreetings[_random.nextInt(_morningGreetings.length)];
    if (h >= 12 && h < 17) return _afternoonGreetings[_random.nextInt(_afternoonGreetings.length)];
    if (h >= 17 && h < 21) return _eveningGreetings[_random.nextInt(_eveningGreetings.length)];
    return _nightGreetings[_random.nextInt(_nightGreetings.length)];
  }

  static Map<String, String> ideaMessage(String name, String ideaTitle, {int? targetHour}) {
    final g = _greeting(targetHour);
    final pools = [
      {'title': ' $g, $name!', 'body': '"$ideaTitle"is waiting to be developed. Ideas die in silence — build it.'},
      {'title': 'Idea Vault check-in', 'body': 'You captured"$ideaTitle". Have you turned thought into action yet?'},
      {'title': 'Your idea matters, $name', 'body': '"$ideaTitle" — one note added today keeps momentum alive.'},
      {'title': 'Capture before it fades', 'body': 'A new thought? Log it in your Vault now."$ideaTitle"started the same way.'},
      {'title': ' $g, $name', 'body': 'The Idea Vault is waiting. Log what\'s on your mind — even one line counts.'},
    ];
    return pools[_random.nextInt(pools.length)];
  }

  static Map<String, String> projectMessage(String name, String projectTitle, {int? targetHour}) {
    final g = _greeting(targetHour);
    final pools = [
      {'title': ' $g, $name', 'body': '"$projectTitle" — where did you leave off? Pick it up today.'},
      {'title': 'Project momentum check', 'body': 'One small task on"$projectTitle" = one step closer to shipped.'},
      {'title': 'Keep building, $name', 'body': '"$projectTitle"is alive and waiting for your next commit.'},
      {'title': 'Stay on target', 'body': 'What\'s the next milestone for"$projectTitle"? Log it now.'},
      {'title': 'Progress is progress', 'body': 'Even 15 minutes on"$projectTitle"moves the needle. Start.'},
    ];
    return pools[_random.nextInt(pools.length)];
  }

  static Map<String, String> researchMessage(String name, String paperTitle, {int? targetHour}) {
    final g = _greeting(targetHour);
    final pools = [
      {'title': ' $g, $name', 'body': '"$paperTitle" — any new notes to add? Consistency beats brilliance.'},
      {'title': 'Research reminder', 'body': 'Add your latest insight to"$paperTitle". Future you will thank you.'},
      {'title': 'Scholar mode: ON', 'body': '"$paperTitle"needs your attention. Even a paragraph matters.'},
      {'title': 'Deep work time, $name', 'body': 'Open"$paperTitle"and spend 20 focused minutes. You\'ve got this.'},
      {'title': 'Knowledge compounds', 'body': 'Every note you add to"$paperTitle"is an investment in your future.'},
    ];
    return pools[_random.nextInt(pools.length)];
  }

  static Map<String, String> jobMessage(String name, String jobTitle, {int? targetHour}) {
    final g = _greeting(targetHour);
    final pools = [
      {'title': ' $g, $name', 'body': '"$jobTitle" — did you follow up? Consistent outreach wins offers.'},
      {'title': 'Career check-in', 'body': 'Status on"$jobTitle"? Update your pipeline while it\'s fresh.'},
      {'title': 'Your next chapter awaits', 'body': '"$jobTitle"is in your pipeline. One follow-up email could change everything.'},
      {'title': 'Stay in the game, $name', 'body': 'Applications go cold fast. Check on"$jobTitle"today.'},
      {'title': 'Follow up wins jobs', 'body': 'Did you hear back about"$jobTitle"? Update your tracker now.'},
    ];
    return pools[_random.nextInt(pools.length)];
  }

  static Map<String, String> streakMessage(String name, int streakDays, {int? targetHour}) {
    final g = _greeting(targetHour);
    if (streakDays == 0) {
      return {'title': ' $g, $name — streak check', 'body': 'Every legend has a reset day. Open the app and start your streak again.'};
    }
    if (streakDays == 1) {
      return {'title': 'Day 1 — you started again, $name!', 'body': 'The hardest day is Day 1. You\'re already past it.'};
    }
    if (streakDays < 7) {
      return {'title': ' $streakDays-day streak — keep it, $name!', 'body': 'You\'ve been consistent for $streakDays days. Don\'t let it break tonight.'};
    }
    if (streakDays < 30) {
      return {'title': ' $streakDays days strong, $name!', 'body': 'Over a week of daily focus. This is what compounding looks like.'};
    }
    return {'title': ' $streakDays-day streak, $name!', 'body': 'A month+ of consistency. You\'ve built something most people never do.'};
  }
}

// ─── Notification Service ─────────────────────────────────────────────────────

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  static final _log = Logger();

  final FlutterLocalNotificationsPlugin _localNotificationsPlugin =
      FlutterLocalNotificationsPlugin();
  AudioPlayer? _tonePlayer;
  bool _isInitialized = false;

  /// Ensures all default notification preferences are initialized
  Future<void> initializePreferences() async {
    final prefs = await SharedPreferences.getInstance();
    if (!prefs.containsKey('notifications_master_enabled')) {
      await prefs.setBool('notifications_master_enabled', true);
    }
    if (!prefs.containsKey('notification_sounds_enabled')) {
      await prefs.setBool('notification_sounds_enabled', true);
    }
    if (!prefs.containsKey('nothing_glyph_notif_enabled')) {
      await prefs.setBool('nothing_glyph_notif_enabled', true);
    }
    if (!prefs.containsKey('velvet_notify_idea_vault')) {
      await prefs.setBool('velvet_notify_idea_vault', true);
    }
    if (!prefs.containsKey('velvet_notify_project_stale')) {
      await prefs.setBool('velvet_notify_project_stale', true);
    }
    if (!prefs.containsKey('velvet_notify_research_paper')) {
      await prefs.setBool('velvet_notify_research_paper', true);
    }
    if (!prefs.containsKey('velvet_notify_job_application')) {
      await prefs.setBool('velvet_notify_job_application', true);
    }
    if (!prefs.containsKey('daily_progress_notification_enabled')) {
      await prefs.setBool('daily_progress_notification_enabled', true);
    }
  }

  /// Debug inspection of notification status & stored preferences
  Future<Map<String, dynamic>> debugNotificationSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final info = {
      'isInitialized': _isInitialized,
      'masterEnabled': prefs.getBool('notifications_master_enabled') ?? true,
      'soundsEnabled': prefs.getBool('notification_sounds_enabled') ?? true,
      'glyphEnabled': prefs.getBool('nothing_glyph_notif_enabled') ?? true,
      'ideaVault': prefs.getBool('velvet_notify_idea_vault') ?? true,
      'projectStale': prefs.getBool('velvet_notify_project_stale') ?? true,
      'researchPaper': prefs.getBool('velvet_notify_research_paper') ?? true,
      'jobApplication': prefs.getBool('velvet_notify_job_application') ?? true,
      'startHour': prefs.getInt('pariyojana_notif_start_hour') ?? 9,
      'endHour': prefs.getInt('pariyojana_notif_end_hour') ?? 22,
      'frequency': prefs.getInt('pariyojana_notif_daily_frequency') ?? 4,
    };
    _log.i('[NotificationService] Settings: $info');
    return info;
  }

  Future<void> _ensureInitialized() async {
    if (!_isInitialized) {
      await initialize();
    }
  }

  // ── Tone playback ───────────────────────────────────────────────────────────

  /// Plays notification chime directly via media stream.
  /// Disposes any existing player instance so rapid consecutive taps
  /// immediately trigger fresh playback without native MediaPlayer state corruption.
  Future<void> playToneDirect([String toneAsset = 'sounds/tone_daily_digest.wav']) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final soundEnabled = prefs.getBool('notification_sounds_enabled') ?? true;
      if (!soundEnabled) return;

      final oldPlayer = _tonePlayer;
      _tonePlayer = null;
      if (oldPlayer != null) {
        try {
          await oldPlayer.stop();
          await oldPlayer.dispose();
        } catch (_) {}
      }

      final player = AudioPlayer();
      _tonePlayer = player;

      // Usage media ensures the sound is NEVER ducked, throttled, or cut short by Android notification stream policy
      await player.setAudioContext(AudioContext(
        android: const AudioContextAndroid(
          isSpeakerphoneOn: false,
          stayAwake: true,
          contentType: AndroidContentType.music,
          usageType: AndroidUsageType.media,
          audioFocus: AndroidAudioFocus.none,
        ),
      ));
      await player.setVolume(1.0);
      await player.play(AssetSource(toneAsset));
    } catch (_) {
      try {
        final fallback = AudioPlayer();
        await fallback.play(AssetSource(toneAsset));
      } catch (_) {}
    }
  }

  // ── Init ────────────────────────────────────────────────────────────────────

  Future<void> initialize() async {
    if (_isInitialized) return;
    await initializePreferences();
    tz.initializeTimeZones();
    try {
      final tzInfo = await FlutterTimezone.getLocalTimezone();
      final String timeZoneName =
          tzInfo.identifier.isNotEmpty ? tzInfo.identifier : 'Asia/Kolkata';
      try {
        tz.setLocalLocation(tz.getLocation(timeZoneName));
      } catch (_) {
        tz.setLocalLocation(tz.getLocation('Asia/Kolkata'));
      }
    } catch (_) {
      tz.setLocalLocation(tz.getLocation('Asia/Kolkata'));
    }

    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings('app_icon');

    const InitializationSettings initializationSettings = InitializationSettings(
      android: initializationSettingsAndroid,
    );

    try {
      await _localNotificationsPlugin.initialize(
        initializationSettings,
        onDidReceiveNotificationResponse: (NotificationResponse response) async {
          // Handle notification action: turn off Nothing Phone glyph lights immediately
          if (response.actionId == 'action_turn_off_glyph') {
            try {
              await GlyphChannel.stopDeliveryProgress();
              await GlyphChannel.clear();
            } catch (_) {}
            return;
          }
          // Handle snooze action: reschedule notification for 1h later
          if (response.actionId == SnoozeNotificationHandler.actionId) {
            try {
              final payload = response.payload;
              // payload may carry title|body encoded; fall back to generic
              await SnoozeNotificationHandler.scheduleSnooze(
                notifId: response.id ?? 9000,
                title:   'Pariyojana Reminder',
                body:    'You asked to be reminded about this.',
                payload: payload,
              );
            } catch (_) {}
            return;
          }
          // Other deep-link / tap handling (existing behaviour)
        },
        onDidReceiveBackgroundNotificationResponse: _onBackgroundAction,
      );
    } catch (e, st) {
      _log.e('[NotificationService] Failed to initialize notifications plugin: $e', error: e, stackTrace: st);
      rethrow;
    }

    // Explicitly create notification channels for modern Android (Android 8+)
    final androidPlugin = _localNotificationsPlugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    if (androidPlugin != null) {
      // Remove legacy channels (their sound/LED settings are immutable).
      for (final legacy in const [
        'pariyojana_alerts_v5',
        'pariyojana_hourly_v4',
        'pariyojana_scheduled_v4',
        'pariyojana_progress_v1',
        'pariyojana_idea_reminders_v1',
        'pariyojana_daily_progress_v1',
      ]) {
        try {
          await androidPlugin.deleteNotificationChannel(legacy);
        } catch (_) {}
      }

      // Alerting channels: LED + custom tone MUST be defined on the channel on
      // Android 8+; per-notification values are ignored there.
      const alertSound = RawResourceAndroidNotificationSound('notification_tone');
      const alertLed = Color(0xFF7C5CFF);
      const alertChannels = <List<String>>[
        [
          'pariyojana_alerts_v6',
          'Smart Alerts',
          'Reminders, progress nudges, and workspace updates from Pariyojana',
        ],
        [
          'pariyojana_hourly_v5',
          'Daily Reminders',
          'Smart personalized nudges based on your actual workspace data',
        ],
        [
          'pariyojana_scheduled_v5',
          'Scheduled Reminders',
          'Your daily focus reminders — projects, research, and follow-ups',
        ],
        [
          'pariyojana_idea_reminders_v2',
          'Idea Reminders',
          'Reminders you set on individual ideas',
        ],
      ];
      for (final c in alertChannels) {
        await androidPlugin.createNotificationChannel(
          AndroidNotificationChannel(
            c[0],
            c[1],
            description: c[2],
            importance: Importance.max,
            playSound: true,
            sound: alertSound,
            audioAttributesUsage: AudioAttributesUsage.notification,
            enableVibration: true,
            enableLights: true,
            ledColor: alertLed,
            showBadge: true,
          ),
        );
      }
      await androidPlugin.createNotificationChannel(
        const AndroidNotificationChannel(
          'pariyojana_daily_progress_v2',
          'Daily Progress Summary',
          description: 'Shows daily active items completed, streaks, and progress summary',
          importance: Importance.high,
          playSound: false,
          enableVibration: false,
        ),
      );
      // Phase 2: Digest channel (DEFAULT importance — non-intrusive morning summary)
      await DigestNotificationService.ensureChannel(androidPlugin);
    }

    _isInitialized = true;
  }

  /// Checks if system-level push notifications are currently granted and enabled by Android OS.
  Future<bool> areNotificationsEnabled() async {
    try {
      final androidPlugin = _localNotificationsPlugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      if (androidPlugin != null) {
        final enabled = await androidPlugin.areNotificationsEnabled();
        if (enabled != null) return enabled;
      }
      final status = await Permission.notification.status;
      return status.isGranted;
    } catch (_) {
      return true;
    }
  }

  /// Checks if the app has exact alarm scheduling permissions on Android.
  Future<bool> canScheduleExactAlarms() async {
    try {
      final androidPlugin = _localNotificationsPlugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      if (androidPlugin != null) {
        final granted = await androidPlugin.canScheduleExactNotifications();
        return granted ?? false;
      }
    } catch (_) {}
    return false;
  }

  /// Opens the device system settings for this app's notifications.
  Future<bool> openAppNotificationSettings() async {
    try {
      return await openAppSettings();
    } catch (_) {
      return false;
    }
  }

  Future<bool> requestPermissions() async {
    await _ensureInitialized();
    bool exactAlarmsGranted = false;
    bool notifGranted = false;
    final AndroidFlutterLocalNotificationsPlugin? androidImplementation =
        _localNotificationsPlugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    if (androidImplementation != null) {
      final res = await androidImplementation.requestNotificationsPermission();
      notifGranted = res ?? false;
      if (!notifGranted) {
        try {
          final permStatus = await Permission.notification.request();
          notifGranted = permStatus.isGranted;
        } catch (_) {}
      }
      try {
        final alreadyGranted = await androidImplementation.canScheduleExactNotifications();
        if (alreadyGranted == true) {
          exactAlarmsGranted = true;
        } else {
          await androidImplementation.requestExactAlarmsPermission();
          final nowGranted = await androidImplementation.canScheduleExactNotifications();
          exactAlarmsGranted = nowGranted == true;
        }
      } catch (_) {
        exactAlarmsGranted = false;
      }
    }
    await NotificationLogger.log(
      'NotificationService',
      'requestPermissions: notificationsEnabled=$notifGranted, exactAlarms=$exactAlarmsGranted',
    );
    return exactAlarmsGranted;
  }

  // ── Core show notification (foreground alerts + Glyph) ──────────────────────

  Future<void> showNotification({
    required int id,
    required String title,
    required String body,
    String? payload,
    String toneAsset = 'sounds/tone_daily_digest.wav',
    NotifCategory category = NotifCategory.system,
    bool playSystemSound = true,
  }) async {
    await _ensureInitialized();
    final prefs = await SharedPreferences.getInstance();
    final masterEnabled = prefs.getBool('notifications_master_enabled') ?? true;
    if (!masterEnabled) {
      _log.w('[NotificationService] Notification $id suppressed because notifications_master_enabled is false');
      return;
    }

    // ── Glyph (Nothing Phone): alternates Pulse ↔ Signature every notification
    // playNotificationGlyph() handles: toggle, 5-second limit, and force-clear.
    // Same behaviour in all modes — no night/day distinction needed.
    final isNothing = await GlyphChannel.isNothingPhone();
    final glyphNotifEnabled = prefs.getBool('nothing_glyph_notif_enabled') ?? true;

    if (isNothing && glyphNotifEnabled) {
      unawaited(GlyphChannel.playNotificationGlyph());
    }

    // Choose vibration + LED color by category
    final vibration = _vibrationFor(category);
    final ledColor = _ledColorFor(category); // for non-Nothing devices with LED

    // ── Category-specific notification actions ────────────────────────────────
    // Each category gets context-aware action labels. "Open App" is generic and
    // feels dead — these feel like the app knows exactly what you need right now.
    final actions = _actionsFor(category, isNothing);

    final soundPref = prefs.getBool('notification_sounds_enabled') ?? true;
    final soundEnabled = soundPref && playSystemSound;

    final AndroidNotificationDetails androidNotificationDetails =
        AndroidNotificationDetails(
      'pariyojana_alerts_v6',
      'Smart Alerts',
      channelDescription: 'Reminders, progress nudges, and workspace updates from Pariyojana',
      importance: Importance.max,
      priority: Priority.max,
      showWhen: true,
      playSound: soundEnabled,
      sound: soundEnabled ? const RawResourceAndroidNotificationSound('notification_tone') : null,
      audioAttributesUsage: AudioAttributesUsage.notification,
      enableVibration: soundPref,
      vibrationPattern: soundPref ? vibration : null,
      color: ledColor,
      ledColor: ledColor,
      ledOnMs: 800,
      ledOffMs: 1200,
      actions: actions,
    );

    final finalAndroidDetails = await LockscreenPrivacyService.applyVisibility(androidNotificationDetails);

    final NotificationDetails notificationDetails = NotificationDetails(
      android: finalAndroidDetails,
    );

    try {
      await _localNotificationsPlugin.show(
        id,
        title,
        body,
        notificationDetails,
        payload: payload,
      );
      _log.i('[NotificationService] Notification shown: id=$id title="$title"');
    } catch (e, st) {
      _log.e('[NotificationService] Error showing notification id=$id: $e', error: e, stackTrace: st);
    }
  }


  // ── Personalized show — auto-picks category message ───────────────────────


  /// Shows a personalized notification using the user's actual data.
  /// Automatically selects message pool, tone, and Glyph animation by [category].
  Future<void> showPersonalized({
    required int id,
    required NotifCategory category,
    required String username,
    String itemTitle = '',
    int streakDays = 0,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final masterEnabled = prefs.getBool('notifications_master_enabled') ?? true;
    if (!masterEnabled) return;

    // Check category-specific toggle
    final categoryKey = _categoryPrefKey(category);
    if (categoryKey != null) {
      final enabled = prefs.getBool(categoryKey) ?? true;
      if (!enabled) return;
    }

    Map<String, String> msg;
    switch (category) {
      case NotifCategory.idea:
        msg = PersonalizedPool.ideaMessage(username, itemTitle);
      case NotifCategory.project:
        msg = PersonalizedPool.projectMessage(username, itemTitle);
      case NotifCategory.research:
        msg = PersonalizedPool.researchMessage(username, itemTitle);
      case NotifCategory.job:
        msg = PersonalizedPool.jobMessage(username, itemTitle);
      case NotifCategory.streak:
        msg = PersonalizedPool.streakMessage(username, streakDays);
      case NotifCategory.system:
        msg = {'title': 'Pariyojana', 'body': 'Your workspace is ready.'};
    }

    await showNotification(
      id: id,
      title: msg['title']!,
      body: msg['body']!,
      toneAsset: _toneFor(category),
      category: category,
    );
  }

  // ── Scheduled daily notification ────────────────────────────────────────────

  Future<void> scheduleDailyNotification({
    required int id,
    required String title,
    required String body,
    required int hour,
    required int minute,
  }) async {
    await _ensureInitialized();
    final prefs = await SharedPreferences.getInstance();
    final masterEnabled = prefs.getBool('notifications_master_enabled') ?? true;
    if (!masterEnabled) return;

    final tz.TZDateTime now = tz.TZDateTime.now(tz.local);
    var scheduledDate = tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);
    if (scheduledDate.isBefore(now)) {
      scheduledDate = scheduledDate.add(const Duration(days: 1));
    }

    final AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
      'pariyojana_scheduled_v5',
      'Daily Reminders',
      channelDescription: 'Your daily focus reminders — projects, research, and follow-ups',
      importance: Importance.max,
      priority: Priority.max,
      playSound: true,
      sound: const RawResourceAndroidNotificationSound('notification_tone'),
      audioAttributesUsage: AudioAttributesUsage.notification,
      enableVibration: true,
      vibrationPattern: Int64List.fromList([0, 500, 200, 500]),
    );

    final finalAndroidDetails = await LockscreenPrivacyService.applyVisibility(androidDetails);
    final notifDetails = NotificationDetails(android: finalAndroidDetails);

    try {
      await _localNotificationsPlugin.zonedSchedule(
        id,
        title,
        body,
        scheduledDate,
        notifDetails,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    } catch (_) {
      await _localNotificationsPlugin.zonedSchedule(
        id,
        title,
        body,
        scheduledDate,
        notifDetails,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    }
  }

  // ── refreshDailySchedules — smart personalized scheduling ──────────────────

  Future<void> refreshDailySchedules({
    required String username,
    required List<String> activeProjectNames,
    List<String> recentIdeaTitles = const [],
    List<String> researchPaperTitles = const [],
    List<String> jobTargetTitles = const [],
    required bool hasUnpublishedPapers,
    required bool hasActiveJobs,
    int startHour = 9,
    int endHour = 22,
    int dailyFrequency = 4,
    int exactMinute = 0,
    dynamic agentGateway,
  }) async {
    await _ensureInitialized();
    // Cancel previous legacy notification IDs
    for (int i = 1001; i <= 1006; i++) {
      try { await _localNotificationsPlugin.cancel(i); } catch (_) {}
    }
    for (int i = 2001; i <= 2024; i++) {
      try { await _localNotificationsPlugin.cancel(i); } catch (_) {}
    }
    for (int h = 0; h < 24; h++) {
      try { await _localNotificationsPlugin.cancel(3000 + h); } catch (_) {}
    }

    final prefs = await SharedPreferences.getInstance();
    final masterEnabled = prefs.getBool('notifications_master_enabled') ?? true;
    if (!masterEnabled) return;

    final activeProjStr  = activeProjectNames.isNotEmpty  ? activeProjectNames.first  : 'your active project';
    final activeIdeaStr  = recentIdeaTitles.isNotEmpty    ? recentIdeaTitles.first    : 'your latest idea';
    final activePaperStr = researchPaperTitles.isNotEmpty ? researchPaperTitles.first : 'your research paper';
    final activeJobStr   = jobTargetTitles.isNotEmpty     ? jobTargetTitles.first     : 'your job application';

    final List<int> targetHours = _computeDistributedHours(
      count: dailyFrequency,
      startHour: startHour,
      endHour: endHour,
    );

    List<Map<String, String>> hourlyMessages = [];

    // Attempt to use AI via agentGateway if configured
    if (agentGateway != null) {
      try {
        final prompt = 'You are a productivity assistant for the Pariyojana workspace app. '
            'Generate exactly 16 notification title and body pairs. '
            'RULES: Every message MUST reference specific item names from this workspace: '
            'Project: "$activeProjStr", Idea: "$activeIdeaStr", Research: "$activePaperStr", Job: "$activeJobStr". '
            'Address the user by name: "$username". '
            'Keep the tone warm, personal, motivational. Do NOT be generic. '
            'Do NOT use fictional characters, brand names, or copyrighted references. '
            'Return ONLY a JSON array of 16 objects: [{"title": "Title", "body": "Body"}]';

        final responseStr = await agentGateway.dispatchPrompt(prompt);
        final jsonStart = responseStr.indexOf('[');
        final jsonEnd = responseStr.lastIndexOf(']');
        if (jsonStart != -1 && jsonEnd != -1 && jsonEnd > jsonStart) {
          final jsonSub = responseStr.substring(jsonStart, jsonEnd + 1);
          final parsed = (jsonDecode(jsonSub) as List<dynamic>);
          for (final item in parsed) {
            if (item is Map<String, dynamic> && item.containsKey('title') && item.containsKey('body')) {
              hourlyMessages.add({
                'title': item['title'].toString(),
                'body': item['body'].toString(),
              });
            }
          }
        }
      } catch (_) {}
    }

    // ── Fallback: rich personalized local message pool ──────────────────────
    if (hourlyMessages.isEmpty) {
      final Map<int, NotifCategory> categoryByHour = {
        9: NotifCategory.idea,
        10: NotifCategory.project,
        11: NotifCategory.research,
        12: NotifCategory.job,
        13: NotifCategory.project,
        14: NotifCategory.idea,
        15: NotifCategory.research,
        16: NotifCategory.job,
        17: NotifCategory.project,
        18: NotifCategory.idea,
        19: NotifCategory.research,
        20: NotifCategory.streak,
        21: NotifCategory.job,
        22: NotifCategory.streak,
      };

      for (final h in targetHours) {
        final cat = categoryByHour[h] ?? NotifCategory.idea;
        Map<String, String> msg;
        switch (cat) {
          case NotifCategory.idea:
            msg = PersonalizedPool.ideaMessage(username, activeIdeaStr, targetHour: h);
          case NotifCategory.project:
            msg = PersonalizedPool.projectMessage(username, activeProjStr, targetHour: h);
          case NotifCategory.research:
            msg = PersonalizedPool.researchMessage(username, activePaperStr, targetHour: h);
          case NotifCategory.job:
            msg = PersonalizedPool.jobMessage(username, activeJobStr, targetHour: h);
          case NotifCategory.streak:
            msg = PersonalizedPool.streakMessage(username, 0, targetHour: h);
          case NotifCategory.system:
            final g = PersonalizedPool._greeting(h);
            msg = {'title': ' $g, $username', 'body': 'Check in on your workspace, $username.'};
        }
        hourlyMessages.add(msg);
      }
    }

    // ── Enforce strict slot-time greeting sanitation ────────────────────────
    for (int i = 0; i < targetHours.length && i < hourlyMessages.length; i++) {
      final hour = targetHours[i];
      final greeting = PersonalizedPool._greeting(hour);
      var title = hourlyMessages[i]['title'] ?? 'Pariyojana';
      final body = hourlyMessages[i]['body'] ?? 'Check in on your workspace';

      if (hour >= 12 && hour < 17) {
        // Afternoon slot: replace any morning or evening greetings with afternoon greeting
        title = title.replaceAll(RegExp(r'Good morning|Rise and shine|Morning Sunshine|Good evening|Late night', caseSensitive: false), greeting);
      } else if (hour >= 17 && hour < 21) {
        // Evening slot: replace any morning or afternoon greetings with evening greeting
        title = title.replaceAll(RegExp(r'Good morning|Rise and shine|Morning Sunshine|Good afternoon|Late night', caseSensitive: false), greeting);
      } else if (hour >= 21 || hour < 5) {
        // Night slot: replace any morning, afternoon, or evening greetings with night greeting
        title = title.replaceAll(RegExp(r'Good morning|Rise and shine|Morning Sunshine|Good afternoon|Good evening', caseSensitive: false), greeting);
      } else if (hour >= 5 && hour < 12) {
        // Morning slot: replace any afternoon or night greetings with morning greeting
        title = title.replaceAll(RegExp(r'Good afternoon|Good evening|Late night', caseSensitive: false), greeting);
      }
      hourlyMessages[i] = {'title': title, 'body': body};
    }

    final AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
      'pariyojana_hourly_v5',
      'Daily Reminders',
      channelDescription: 'Smart personalized nudges based on your actual workspace data',
      importance: Importance.max,
      priority: Priority.max,
      tag: 'pariyojana_daily_nudge',
      playSound: true,
      sound: const RawResourceAndroidNotificationSound('notification_tone'),
      audioAttributesUsage: AudioAttributesUsage.notification,
      enableVibration: true,
      vibrationPattern: Int64List.fromList([0, 400, 150, 400]),
    );

    tz.Location scheduleLocation;
    try {
      scheduleLocation = tz.local;
    } catch (_) {
      scheduleLocation = tz.UTC;
    }

    _log.i('[NotificationService] refreshDailySchedules: scheduling targetHours=$targetHours (window: $startHour:00 - $endHour:00, freq=$dailyFrequency)');

    for (int i = 0; i < targetHours.length && i < hourlyMessages.length; i++) {
      final hour = targetHours[i];
      final msg = hourlyMessages[i];
      final minute = (dailyFrequency == 1 && i == 0) ? exactMinute : 0;

      final tz.TZDateTime nowLocal = tz.TZDateTime.now(scheduleLocation);
      var scheduledDate = tz.TZDateTime(scheduleLocation, nowLocal.year, nowLocal.month, nowLocal.day, hour, minute);
      if (scheduledDate.isBefore(nowLocal)) {
        scheduledDate = scheduledDate.add(const Duration(days: 1));
      }

      final int notifId = 3000 + hour;

      try {
        await _localNotificationsPlugin.zonedSchedule(
          notifId,
          msg['title']!,
          msg['body']!,
          scheduledDate,
          NotificationDetails(android: androidDetails),
          androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
          uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
          matchDateTimeComponents: DateTimeComponents.time,
        );
        _log.i('[NotificationService] Armed alarm id=$notifId at $scheduledDate (exact)');
      } catch (e) {
        // Fallback to inexact scheduling if exact alarms are restricted by the system
        try {
          await _localNotificationsPlugin.zonedSchedule(
            notifId,
            msg['title']!,
            msg['body']!,
            scheduledDate,
            NotificationDetails(android: androidDetails),
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
            matchDateTimeComponents: DateTimeComponents.time,
          );
          _log.i('[NotificationService] Armed alarm id=$notifId at $scheduledDate (inexact fallback)');
        } catch (ex) {
          _log.e('[NotificationService] Failed to schedule alarm id=$notifId: $ex');
        }
      }
    }

    // Dedicated Daily Spin Idea (11:30) & Daily Diya Streak (20:30) alerts
    await scheduleDailyNotification(
      id: 3101,
      title: 'Light Today\'s Diya, $username',
      body: 'Log one quick check-in or focus sprint to keep your daily streak burning.',
      hour: 20,
      minute: 30,
    );
    await scheduleDailyNotification(
      id: 3102,
      title: 'Daily Idea Spin Ready',
      body: 'Spin the Idea Slot Machine to spark a fresh project or research angle today.',
      hour: 11,
      minute: 30,
    );
  }

  /// Dispatches all 4 daily notifications immediately (for user testing & verification)
  Future<void> testAllDailyNotificationsNow({
    required String username,
    required List<String> activeProjectNames,
    List<String> recentIdeaTitles = const [],
    List<String> researchPaperTitles = const [],
    List<String> jobTargetTitles = const [],
    int count = 4,
  }) async {
    await _ensureInitialized();
    await requestPermissions();

    final activeProjStr  = activeProjectNames.isNotEmpty  ? activeProjectNames.first  : 'Pariyojana Core Engine';
    final activeIdeaStr  = recentIdeaTitles.isNotEmpty    ? recentIdeaTitles.first    : 'Next-Gen Encrypted Pipeline';
    final activePaperStr = researchPaperTitles.isNotEmpty ? researchPaperTitles.first : 'Zero-Trust Architecture Spec';
    final activeJobStr   = jobTargetTitles.isNotEmpty     ? jobTargetTitles.first     : 'Staff Software Architect';

    final testItems = [
      PersonalizedPool.ideaMessage(username, activeIdeaStr, targetHour: 9),
      PersonalizedPool.projectMessage(username, activeProjStr, targetHour: 13),
      PersonalizedPool.researchMessage(username, activePaperStr, targetHour: 18),
      PersonalizedPool.jobMessage(username, activeJobStr, targetHour: 22),
    ];

    final categories = [
      NotifCategory.idea,
      NotifCategory.project,
      NotifCategory.research,
      NotifCategory.job,
    ];

    for (int i = 0; i < count && i < testItems.length; i++) {
      final msg = testItems[i];
      final cat = categories[i];
      await showNotification(
        id: 7001 + i,
        title: msg['title'] ??'Daily Alert ${i + 1}',
        body: msg['body'] ?? 'Your daily focus reminder from Pariyojana',
        category: cat,
      );
      // Small pause between notifications so the Android notification shade displays all 4 cleanly
      await Future.delayed(const Duration(milliseconds: 300));
    }
  }

  /// Verification method to test initialization, permissions, and immediate alert delivery
  Future<bool> testNotificationFlow() async {
    try {
      _log.i('[NotificationService] Starting notification verification flow...');
      await initialize();
      final hasPerms = await requestPermissions();
      _log.i('[NotificationService] Exact alarms / permissions status: $hasPerms');

      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('notifications_master_enabled', true);

      await showNotification(
        id: 9999,
        title: 'Notification Test Passed',
        body: 'Alerts, sound chime, and device vibration are working perfectly!',
        category: NotifCategory.system,
      );
      _log.i('[NotificationService] Verification test notification fired successfully.');
      return true;
    } catch (e, st) {
      _log.e('[NotificationService] Verification flow failed: $e', error: e, stackTrace: st);
      return false;
    }
  }

  /// Schedules [count] real, personalized workspace notifications spaced [intervalMinutes] apart.
  /// Used for live device verification to ensure full melodic chime, vibration,
  /// Nothing Glyph patterns, and rich action buttons fire at precise intervals.
  Future<List<DateTime>> armRealMinuteBatch({
    String? username,
    int count = 2,
    int intervalMinutes = 1,
  }) async {
    await _ensureInitialized();
    await requestPermissions();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('notifications_master_enabled', true);
    final uname = username ?? 'Explorer';

    final realItems = [
      {
        'msg': PersonalizedPool.projectMessage(uname, 'Pariyojana Workspace', targetHour: 9),
        'cat': NotifCategory.project,
      },
      {
        'msg': PersonalizedPool.ideaMessage(uname, 'Encrypted Sovereign Engine', targetHour: 13),
        'cat': NotifCategory.idea,
      },
      {
        'msg': PersonalizedPool.researchMessage(uname, 'Local AI Privacy Spec', targetHour: 18),
        'cat': NotifCategory.research,
      },
      {
        'msg': PersonalizedPool.jobMessage(uname, 'Lead Mobile Architect', targetHour: 22),
        'cat': NotifCategory.job,
      },
    ];

    tz.Location scheduleLocation;
    try {
      scheduleLocation = tz.local;
    } catch (_) {
      scheduleLocation = tz.UTC;
    }

    final tz.TZDateTime now = tz.TZDateTime.now(scheduleLocation);
    final List<DateTime> fireTimes = [];

    for (int i = 0; i < count && i < realItems.length; i++) {
      final scheduledDate = now.add(Duration(minutes: (i + 1) * intervalMinutes));
      fireTimes.add(scheduledDate);
      final item = realItems[i];
      final msg = item['msg'] as Map<String, String>;
      final cat = item['cat'] as NotifCategory;
      final int notifId = 8800 + i;

      final isNothing = await GlyphChannel.isNothingPhone();
      final actions = _actionsFor(cat, isNothing);
      final ledColor = _ledColorFor(cat);
      final vibration = _vibrationFor(cat);

      final AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
        'pariyojana_alerts_v6',
        'Smart Alerts',
        channelDescription: 'Reminders, progress nudges, and workspace updates from Pariyojana',
        importance: Importance.max,
        priority: Priority.max,
        playSound: true,
        sound: const RawResourceAndroidNotificationSound('notification_tone'),
        audioAttributesUsage: AudioAttributesUsage.notification,
        enableVibration: true,
        vibrationPattern: vibration,
        color: ledColor,
        ledColor: ledColor,
        ledOnMs: 800,
        ledOffMs: 1200,
        actions: actions,
      );

      try {
        await _localNotificationsPlugin.zonedSchedule(
          notifId,
          msg['title']!,
          msg['body']!,
          scheduledDate,
          NotificationDetails(android: androidDetails),
          androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
          uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
        );
        _log.i('[NotificationService] ⏰ Armed REAL notification #${i + 1} (id=$notifId) for $scheduledDate (exact)');
      } catch (e) {
        _log.w('[NotificationService] Exact schedule failed, falling back to inexact: $e');
        await _localNotificationsPlugin.zonedSchedule(
          notifId,
          msg['title']!,
          msg['body']!,
          scheduledDate,
          NotificationDetails(android: androidDetails),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
        );
      }
    }
    return fireTimes;
  }

  static List<int> _computeDistributedHours({
    required int count,
    int startHour = 9,
    int endHour = 22,
  }) {
    final clamped = count.clamp(1, 12);
    if (clamped == 1) return [startHour];

    final int span = (endHour >= startHour) ? (endHour - startHour) : (24 - startHour + endHour);
    final double step = (clamped > 1 && span > 0) ? span / (clamped - 1) : 1.0;
    final List<int> result = [];
    for (int i = 0; i < clamped; i++) {
      final int h = ((startHour + (i * step).round()) % 24);
      if (!result.contains(h)) {
        result.add(h);
      }
    }
    if (result.isEmpty) result.add(startHour);
    return result;
  }

  // ── Idea Vault reminder ─────────────────────────────────────────────────────

  static const MethodChannel _ttsAlarmChannel =
      MethodChannel('com.navii.pariyojana/tts_alarm');

  Future<void> speakReminderPreview(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    try {
      if (Platform.isAndroid) {
        await _ttsAlarmChannel.invokeMethod('speakNow', {'text': trimmed});
      }
    } catch (_) {}
  }

  Future<void> scheduleIdeaReminder({
    required int ideaId,
    required String title,
    required String body,
    required DateTime scheduledDateTime,
    bool isRecurring = false,
    bool speakWithTts = true,
  }) async {
    await _ensureInitialized();
    final prefs = await SharedPreferences.getInstance();
    final masterEnabled = prefs.getBool('notifications_master_enabled') ?? true;
    if (!masterEnabled) return;

    final AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
      'pariyojana_idea_reminders_v2',
      'Pariyojana Idea Vault Reminders',
      channelDescription: 'Custom scheduled notifications and reminders for your captured ideas',
      importance: Importance.max,
      priority: Priority.high,
      playSound: true,
      sound: const RawResourceAndroidNotificationSound('notification_tone'),
      audioAttributesUsage: AudioAttributesUsage.notification,
      enableVibration: true,
      vibrationPattern: Int64List.fromList([0, 500, 200, 500]),
    );

    tz.Location scheduleLocation;
    try {
      scheduleLocation = tz.local;
    } catch (_) {
      scheduleLocation = tz.UTC;
    }

    final tz.TZDateTime tzScheduled = tz.TZDateTime.from(scheduledDateTime, scheduleLocation);
    final int notifId = 50000 + (ideaId % 10000);

    try {
      await _localNotificationsPlugin.zonedSchedule(
        notifId,
        title,
        body,
        tzScheduled,
        NotificationDetails(android: androidDetails),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: isRecurring ? DateTimeComponents.time : null,
      );
      if (Platform.isAndroid) {
        if (speakWithTts) {
          await _ttsAlarmChannel.invokeMethod('scheduleTtsReminder', {
            'ideaId': ideaId,
            'title': title,
            'body': body,
            'triggerAtMillis': scheduledDateTime.millisecondsSinceEpoch,
            'isRecurring': isRecurring,
            'hour': scheduledDateTime.hour,
            'minute': scheduledDateTime.minute,
          }).catchError((_) {});
        } else {
          await _ttsAlarmChannel.invokeMethod('cancelTtsReminder', {
            'ideaId': ideaId,
          }).catchError((_) {});
        }
      }
    } catch (e) {
      await showNotification(
        id: notifId,
        title: title,
        body: body,
      );
      if (speakWithTts) {
        await speakReminderPreview('$title. $body');
      }
    }
  }

  Future<void> cancelIdeaReminder(int ideaId) async {
    final int notifId = 50000 + (ideaId % 10000);
    await _localNotificationsPlugin.cancel(notifId);
    try {
      if (Platform.isAndroid) {
        await _ttsAlarmChannel.invokeMethod('cancelTtsReminder', {
          'ideaId': ideaId,
        });
      }
    } catch (_) {}
  }

  /// Cancel any single notification by its ID.
  /// Used by [NotificationScheduler] and other callers that manage their own IDs.
  Future<void> cancelById(int id) async {
    await _localNotificationsPlugin.cancel(id);
  }

  /// Cancel all active and pending scheduled notifications.
  Future<void> cancelAllNotifications() async {
    await _ensureInitialized();
    await _localNotificationsPlugin.cancelAll();
  }

  // ── Daily Progress Notification ─────────────────────────────────────────────

  Future<void> showDailyProgressNotification({
    required int progress,
    required dynamic metrics,
    int triggerHour = 20,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final masterEnabled = prefs.getBool('notifications_master_enabled') ?? true;
    final progressEnabled = prefs.getBool('daily_progress_notification_enabled') ?? true;
    if (!masterEnabled || !progressEnabled) return;

    final hoursLeft = ((triggerHour + 4) - DateTime.now().hour).clamp(0, 24);

    final String title = progress == 0
        ?'Nothing done yet today!'
        : ' $progress% complete — ${hoursLeft}h left';

    final List<String> compactParts = [];
    if (metrics.streakAtRisk == true) compactParts.add('Streak at risk');
    if ((metrics.overdueTaskCount as int) > 0) {
      compactParts.add('${metrics.overdueTaskCount} task${metrics.overdueTaskCount == 1 ? '' : 's'} overdue');
    }
    if ((metrics.ideasCapturedToday as int) < (metrics.dailyIdeaQuota as int)) {
      final remaining = (metrics.dailyIdeaQuota as int) - (metrics.ideasCapturedToday as int);
      compactParts.add(' $remaining idea${remaining == 1 ?'' : 's'} to capture');
    }
    final String body = compactParts.isEmpty
        ? 'Almost there — keep going!'
        : compactParts.join('  •  ');

    final streakLine = metrics.streakAtRisk == true
        ?'Streak → at risk (open the app to save it!)'
        : 'Streak → safe';
    final taskTotal = metrics.totalActiveTasks as int;
    final taskOverdue = metrics.overdueTaskCount as int;
    final taskDone = (taskTotal - taskOverdue).clamp(0, taskTotal);
    final taskLine = 'Tasks → $taskDone / $taskTotal active (${taskOverdue > 0 ?'$taskOverdue overdue' : 'all on track'})';
    final ideaLine = 'Ideas → ${metrics.ideasCapturedToday} / ${metrics.dailyIdeaQuota} captured today';
    final expandedText = '$streakLine\n$taskLine\n$ideaLine';

    final BigTextStyleInformation bigTextStyle = BigTextStyleInformation(
      expandedText,
      htmlFormatBigText: false,
      contentTitle: title,
      summaryText: 'PARIYOJANA Daily Progress',
    );

    final AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
      'pariyojana_daily_progress_v2',
      'Daily Progress',
      channelDescription: 'End-of-day productivity progress — streak, tasks and idea quota',
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
      showProgress: true,
      maxProgress: 100,
      progress: progress,
      indeterminate: false,
      ongoing: false,
      autoCancel: true,
      showWhen: true,
      playSound: false,
      enableVibration: false,
      styleInformation: bigTextStyle,
      actions: const [
        AndroidNotificationAction(
          'action_open_workspace',
          'Open Workspace',
          showsUserInterface: true,
          cancelNotification: true,
        ),
        AndroidNotificationAction(
          'action_quick_idea',
          'Quick Idea',
          showsUserInterface: true,
          cancelNotification: true,
        ),
      ],
    );

    await _localNotificationsPlugin.show(
      9000,
      title,
      body,
      NotificationDetails(android: androidDetails),
      payload: 'daily_progress',
    );
  }

  Future<void> cancelDailyProgressNotification() async {
    await _localNotificationsPlugin.cancel(9000);
  }

  // ── Private helpers ─────────────────────────────────────────────────────────

  static String _toneFor(NotifCategory category) {
    switch (category) {
      case NotifCategory.streak:
        return 'sounds/tone_daily_digest.wav';
      case NotifCategory.idea:
        return 'sounds/tone_daily_digest.wav';
      default:
        return 'sounds/tone_daily_digest.wav';
    }
  }

  static Int64List _vibrationFor(NotifCategory category) {
    switch (category) {
      case NotifCategory.streak:
        // More urgent double-pulse
        return Int64List.fromList([0, 300, 100, 300, 100, 300]);
      case NotifCategory.idea:
        return Int64List.fromList([0, 200, 100, 400]);
      case NotifCategory.project:
        return Int64List.fromList([0, 400, 150, 300]);
      case NotifCategory.research:
        return Int64List.fromList([0, 300, 100, 200]);
      case NotifCategory.job:
        return Int64List.fromList([0, 500, 200, 500]);
      default:
        return Int64List.fromList([0, 500, 200, 500]);
    }
  }

  static String? _categoryPrefKey(NotifCategory category) {
    switch (category) {
      case NotifCategory.idea:    return 'velvet_notify_idea_vault';
      case NotifCategory.project: return 'velvet_notify_project_stale';
      case NotifCategory.research:return 'velvet_notify_research_paper';
      case NotifCategory.job:     return 'velvet_notify_job_application';
      default: return null;
    }
  }

  /// Maps a notification category to a glyph progress fill level (0-100).
  ///
  /// This is the delivery-app model: each category type has a distinct LED fill
  /// so the user can tell what kind of notification arrived just by glancing at
  /// the glyph, without unlocking the phone.
  ///
  ///  streak   = 100% — urgent, full bar, looks like a fire alarm on the phone
  ///  job      =  80% — high priority career item
  ///  project  =  75% — active workspace nudge
  ///  research =  65% — deep work reminder
  /// Context-aware notification actions per category.
  ///
  /// Generic "Open App" feels dead. These feel like the app read your mind:
  /// streak → "Keep It Alive!" + "Use Shield"
  /// idea → "Capture Now"+ "Add Context"
  /// project → "Update Status" + "Log Progress"
  /// research → "Add a Note"+ "Open Paper"
  /// job → "Follow Up"+ "Update Tracker"
  /// system → "Open Pariyojana"(minimal)
  ///
  static List<AndroidNotificationAction> _actionsFor(
      NotifCategory category, bool isNothing) {
    List<AndroidNotificationAction> base;
    switch (category) {
      case NotifCategory.streak:
        base = const [
          AndroidNotificationAction('action_open', 'Keep It Alive!',
              showsUserInterface: true),
        ];
      case NotifCategory.idea:
        base = const [
          AndroidNotificationAction('action_open', 'Capture Now',
              showsUserInterface: true),
          AndroidNotificationAction('action_bookmark', 'Add Context',
              showsUserInterface: false),
        ];
      case NotifCategory.project:
        base = const [
          AndroidNotificationAction('action_open', 'Update Status',
              showsUserInterface: true),
          AndroidNotificationAction('action_bookmark', 'Log Progress',
              showsUserInterface: false),
        ];
      case NotifCategory.research:
        base = const [
          AndroidNotificationAction('action_open', 'Add a Note',
              showsUserInterface: true),
          AndroidNotificationAction('action_bookmark', 'Open Paper',
              showsUserInterface: false),
        ];
      case NotifCategory.job:
        base = const [
          AndroidNotificationAction('action_open', 'Follow Up',
              showsUserInterface: true),
          AndroidNotificationAction('action_bookmark', 'Update Tracker',
              showsUserInterface: false),
        ];
      case NotifCategory.system:
        base = const [
          AndroidNotificationAction('action_open', 'Open Pariyojana',
              showsUserInterface: true),
        ];
    }
    // Nothing Phone: add "Turn Off Lights" as last action so user can clear glyph any time
    if (isNothing) {
      return [
        ...base,
        const AndroidNotificationAction(
          'action_turn_off_glyph',
          'Turn Off Lights',
          showsUserInterface: false,
        ),
      ];
    }
    return base;
  }

  /// Notification LED color per category — works on any Android device that
  /// has a hardware notification LED (including most mid-range phones).
  ///
  /// Color legend (memorisable at a glance):
  /// streak = amber — fire/urgency
  /// job = blue — professional
  /// project = green — active work
  /// research = purple — deep thinking
  /// idea = teal — creativity
  /// system = white — neutral
  static Color _ledColorFor(NotifCategory category) {
    switch (category) {
      case NotifCategory.streak:   return const Color(0xFFFFA500); // amber
      case NotifCategory.job:      return const Color(0xFF2196F3); // blue
      case NotifCategory.project:  return const Color(0xFF4CAF50); // green
      case NotifCategory.research: return const Color(0xFF9C27B0); // purple
      case NotifCategory.idea:     return const Color(0xFF00BCD4); // teal
      case NotifCategory.system:   return const Color(0xFFFFFFFF); // white
    }
  }
}
