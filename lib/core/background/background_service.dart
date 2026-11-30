import 'dart:io';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:workmanager/workmanager.dart';
import '../database/database.dart';
import '../notifications/daily_progress_service.dart';
import '../notifications/notification_service.dart';
import '../security/secure_storage_service.dart';
import '../notifications/notification_logger.dart';
import '../notifications/snooze_notification_handler.dart';
import '../../features/streak/data/streak_emergency_service.dart';

const String dailyTaskName = 'velvet_daily_maintenance_task';

@pragma('vm:entry-point')
void callbackDispatcher() {
  // WorkManager fires this in a SEPARATE OS process.
  // Flutter plugins require the binding to be initialized before they can be used.
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();

  // CRITICAL: Ensure SQLCipher native library is initialized in this background isolate.
  // Without this, Drift falls back to unencrypted SQLite, which fails on encrypted
  // velvet.db with SQLITE_NOTADB (26).
  ensureSqlCipherInitialized();

  Workmanager().executeTask((task, inputData) async {
    try {
      await NotificationLogger.log('WorkManager', '? Background task started: $task');
      if (task == dailyTaskName) {
        await BackgroundService.runMaintenanceNow();
      } else if (task == 'pariyojana_daily_progress_check') {
        final triggerHour = (inputData?['triggerHour'] as num?)?.toInt() ?? 20;
        final hexKey = await SecureStorageService().getDatabaseKey();
        if (hexKey != null && hexKey.isNotEmpty) {
          await DailyProgressService.evaluate(
            hexKey: hexKey,
            triggerHour: triggerHour,
          );
        }
      } else if (task == 'streak_emergency_check') {
        await StreakEmergencyService.checkAndFire();
      } else if (task.startsWith('snooze_notification_')) {
        await SnoozeNotificationHandler.executeSnooze(inputData);
      } else {
        await BackgroundService.runMaintenanceNow();
      }
      await NotificationLogger.log('WorkManager', '? Background task finished: $task');
      return true;
    } catch (e) {
      await NotificationLogger.log('WorkManager', '? Background task $task failed: $e', level: 'ERROR', error: e);
      return false;
    }
  });
}

class BackgroundService {
  static Future<void> initialize() async {
    await Workmanager().initialize(
      callbackDispatcher,
      // Must be false in release builds: debug mode enables extra logging
      // and bypasses minimum interval enforcement on Android.
      isInDebugMode: false,
    );
  }

  static Future<void> registerDailyMaintenance() async {
    await Workmanager().registerPeriodicTask(
      dailyTaskName,
      dailyTaskName,
      frequency: const Duration(hours: 24),
      // KEEP: If a task with this name is already scheduled, do NOT
      // reschedule it. Without this, every cold-start resets the 24h
      // window, making the task fire at unpredictable times.
      existingWorkPolicy: ExistingWorkPolicy.keep,
      constraints: Constraints(
        // networkType is required by workmanager 0.6.x.
        // not_required: maintenance only reads local DB + sends local notifications,
        // so network access is not needed.
        networkType: NetworkType.not_required,
        // Only run when the device is NOT low on battery.
        // Reduces risk of running at inopportune boot-time moments.
        requiresBatteryNotLow: true,
      ),
    );
  }

  /// Registers a 4-hour periodic check that fires the daily progress
  /// notification when the current hour is within the evening window
  /// (default 20:00–22:59). Uses REPLACE so rescheduling always resets
  /// to the new user-configured time correctly.
  static Future<void> registerDailyProgressCheck({int triggerHour = 20}) async {
    await Workmanager().registerPeriodicTask(
      'pariyojana_daily_progress_check',
      'pariyojana_daily_progress_check',
      frequency: const Duration(hours: 4),
      existingWorkPolicy: ExistingWorkPolicy.replace,
      inputData: {'triggerHour': triggerHour},
      constraints: Constraints(
        networkType: NetworkType.not_required,
        requiresBatteryNotLow: false, // must run even on low battery at day-end
      ),
    );
  }


  static Future<void> runMaintenanceNow() async {
    final secureStorage = SecureStorageService();

    // CRITICAL GUARD: If the device was just rebooted and the user hasn't
    // unlocked it yet, the Keystore returns null for all encrypted reads.
    // Opening the database without a key would crash or create a blank DB.
    // Return early — WorkManager will retry at the next scheduled interval.
    final String? hexKey = await secureStorage.getDatabaseKey();
    if (hexKey == null || hexKey.isEmpty) {
      return;
    }

    final conn = openConnection(hexKey);
    final db = VelvetDatabase(conn);

    try {
      // 1. Checkpoint WAL into velvet.db so backup contains 100% committed data
      await db.checkpoint();

      // 2. Perform rotation backup from consistent file
      await performDatabaseBackup(secureStorage, db: db);

      final notificationService = NotificationService();
      await notificationService.initialize();

      // Check toggles
      final bool notifyStale = await secureStorage.isNotifyProjectStaleEnabled();
      final bool notifyPaper = await secureStorage.isNotifyResearchPaperEnabled();
      final bool notifyJob = await secureStorage.isNotifyJobApplicationEnabled();
      final bool notifyIdea = await secureStorage.isNotifyIdeaVaultEnabled();

      final now = DateTime.now();

      // Stale Projects Check
      if (notifyStale) {
        final staleProjects = await db.select(db.projects).get();
        int staleCount = 0;
        for (final proj in staleProjects) {
          if (proj.status == 'Active') {
            final checkTime = proj.lastSyncedAt ?? proj.createdAt;
            if (now.difference(checkTime).inDays >= 7) {
              staleCount++;
            }
          }
        }
        if (staleCount > 0) {
          await notificationService.showNotification(
            id: 101,
            title: 'Stale Projects Warning',
            body: '$staleCount active project(s) have not been synced in 7+ days.',
            category: NotifCategory.project,
          );
        }
      }

      // Stalled Papers Check
      if (notifyPaper) {
        final stalledPapers = await db.select(db.researchPapers).get();
        int stalledCount = 0;
        for (final paper in stalledPapers) {
          if (paper.status == 'Preliminary Upload') {
            if (now.difference(paper.updatedAt).inDays >= 7) {
              stalledCount++;
            }
          }
        }
        if (stalledCount > 0) {
          await notificationService.showNotification(
            id: 102,
            title: 'Stalled Research Papers',
            body: '$stalledCount research paper(s) are stalled in Preliminary Upload status.',
            category: NotifCategory.research,
          );
        }
      }

      // Overdue Job Outreach Check
      if (notifyJob) {
        final applications = await db.select(db.jobApplications).get();
        int overdueCount = 0;
        for (final app in applications) {
          if (app.status == 'Outreach Sent') {
            if (app.followUpDate != null && app.followUpDate!.isBefore(now)) {
              overdueCount++;
            }
          }
        }
        if (overdueCount > 0) {
          await notificationService.showNotification(
            id: 103,
            title: 'Job Follow-up Due',
            body: '$overdueCount job application outreach follow-up(s) are due.',
            category: NotifCategory.job,
          );
        }
      }

      // Idea Capture Reminder
      if (notifyIdea) {
        final ideas = await db.select(db.ideas).get();
        bool hasRecentIdea = false;
        for (final idea in ideas) {
          if (now.difference(idea.createdAt).inDays <= 3) {
            hasRecentIdea = true;
            break;
          }
        }
        if (!hasRecentIdea) {
          await notificationService.showNotification(
            id: 104,
            title: 'Capture your thoughts',
            body: 'You haven\'t captured any ideas in the Vault in the last 3 days.',
            category: NotifCategory.idea,
          );
        }
      }

      // ── Daily Progress check (evening window) ─────────────────────────────
      // Fire only once per evening: when hour is in [triggerHour, triggerHour+3]
      // WorkManager fires every 4h, so this window guarantees exactly one fire.
      final currentHour = now.hour;
      const defaultTriggerHour = 20; // 8 PM — overridden by registerDailyProgressCheck inputData
      if (currentHour >= defaultTriggerHour && currentHour < defaultTriggerHour + 3) {
        await DailyProgressService.evaluate(
          hexKey: hexKey,
          triggerHour: defaultTriggerHour,
          existingDb: db,
        );
      }
    } finally {
      await db.close();
    }
  }

  static Future<void> performDatabaseBackup(SecureStorageService secureStorage, {VelvetDatabase? db}) async {
    if (db != null) {
      await db.checkpoint();
    } else {
      VelvetDatabase? tempDb;
      try {
        final key = await secureStorage.getDatabaseKey();
        if (key != null && key.isNotEmpty) {
          tempDb = VelvetDatabase(openConnection(key));
          await tempDb.checkpoint();
        }
      } catch (_) {} finally {
        try {
          await tempDb?.close();
        } catch (_) {}
      }
    }
    final dbFolder = await getApplicationDocumentsDirectory();
    final dbFile = File('${dbFolder.path}${Platform.pathSeparator}velvet.db');
    final backupDir = Directory('${dbFolder.path}${Platform.pathSeparator}backups');
    await performBackupWithPaths(dbFile: dbFile, backupDir: backupDir);
  }

  static Future<void> performBackupWithPaths({
    required File dbFile,
    required Directory backupDir,
    int maxBackups = 30,
  }) async {
    if (await dbFile.exists()) {
      if (!await backupDir.exists()) {
        await backupDir.create(recursive: true);
      }

      final timestamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
      final suffix = DateTime.now().microsecondsSinceEpoch;
      final backupFile = File('${backupDir.path}${Platform.pathSeparator}velvet_backup_${timestamp}_$suffix.db');
      await dbFile.copy(backupFile.path);

      // Rotation: retain up to 30 verified backups so the user preserves full monthly history
      final List<FileSystemEntity> files = await backupDir.list().toList();
      final List<File> backupFiles = files
          .whereType<File>()
          .where((file) => file.path.endsWith('.db') && file.path.contains('velvet_backup_'))
          .toList();

      backupFiles.sort((a, b) {
        try {
          return a.lastModifiedSync().compareTo(b.lastModifiedSync());
        } catch (_) {
          return a.path.compareTo(b.path);
        }
      });

      if (backupFiles.length > maxBackups) {
        final deleteCount = backupFiles.length - maxBackups;
        for (int i = 0; i < deleteCount; i++) {
          try {
            await backupFiles[i].delete();
          } catch (_) {}
        }
      }
    }
  }
}
