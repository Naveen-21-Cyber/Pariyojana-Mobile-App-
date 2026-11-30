import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:logger/logger.dart';
import 'package:workmanager/workmanager.dart';

import 'notification_service.dart';

/// Snooze Notification Handler.
///
/// Adds "Remind in 1h" action to notifications and reschedules them
/// as a WorkManager one-shot task after the snooze delay.
///
/// Action ID: 'action_snooze'
/// WorkManager task name: `snooze_notification_<id>`
/// Pref key: 'snooze_enabled' (default: true)
///
/// The rescheduled payload is stored as JSON in WorkManager inputData
/// (non-sensitive content only -- no PII, no keys).
class SnoozeNotificationHandler {
  static final _log = Logger();

  static const _actionId    = 'action_snooze';
  static const _taskPrefix  = 'snooze_notification_';
  static const _defaultMins = 60;

  // -- WorkManager task registration -------------------------------------------

  /// Schedules a one-shot WorkManager task to re-fire a notification
  /// after [delayMinutes] (default 60).
  static Future<void> scheduleSnooze({
    required int    notifId,
    required String title,
    required String body,
    String?  payload,
    int      delayMinutes = _defaultMins,
  }) async {
    final taskName = '$_taskPrefix$notifId';
    try {
      final inputData = <String, dynamic>{
        'notif_id': notifId,
        'title':    title,
        'body':     body,
        if (payload != null) 'payload': payload,
      };
      await Workmanager().registerOneOffTask(
        taskName,
        taskName,
        inputData:         inputData,
        initialDelay:      Duration(minutes: delayMinutes),
        existingWorkPolicy: ExistingWorkPolicy.replace,
        constraints:        Constraints(networkType: NetworkType.not_required),
      );
      _log.i('[SnoozeHandler] snoozed notifId=$notifId for ${delayMinutes}min');
    } catch (e) {
      _log.w('[SnoozeHandler] scheduleSnooze failed: $e');
    }
  }

  // -- WorkManager callback (call from callbackDispatcher in main.dart) --------

  /// Deserialises inputData and re-fires the notification.
  static Future<void> executeSnooze(Map<String, dynamic>? inputData) async {
    if (inputData == null) return;
    try {
      final notifId = (inputData['notif_id'] as int?) ?? 9000;
      final title   = (inputData['title']    as String?) ?? 'Reminder';
      final body    = (inputData['body']     as String?) ?? '';
      final payload = inputData['payload']  as String?;

      final ns = NotificationService();
      await ns.initialize();
      await ns.showNotification(
        id:       notifId,
        title:    title,
        body:     body,
        payload:  payload,
        category: NotifCategory.system,
      );
      _log.i('[SnoozeHandler] re-fired notifId=$notifId');
    } catch (e) {
      _log.w('[SnoozeHandler] executeSnooze error: $e');
    }
  }

  // -- Action ID accessor (used by notification_service action wiring) ----------

  static String get actionId => _actionId;

  // -- Android action builder helper ------------------------------------------

  /// Returns [AndroidNotificationAction] for the snooze button.
  /// Import flutter_local_notifications where needed.
  static const snoozeAction = AndroidNotificationAction(
    _actionId,
    'Remind in 1h',
    cancelNotification: true,
    showsUserInterface: false,
  );
}
