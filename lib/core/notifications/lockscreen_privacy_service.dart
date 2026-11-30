import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:logger/logger.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Lockscreen Privacy Mode.
///
/// When enabled, all notifications show a sanitized public version
/// ("You have a Pariyojana update") on the lockscreen.
/// The real title/body appear only after device unlock.
///
/// Pref key: 'lockscreen_privacy_mode' (default: false)
///
/// Usage: wrap every AndroidNotificationDetails builder with
/// [LockscreenPrivacyService.applyVisibility] before showing the notification.
class LockscreenPrivacyService {
  static final _log = Logger();
  static const _prefKey = 'lockscreen_privacy_mode';

  static const _publicTitle = 'You have a Pariyojana update';

  // -- Preference access -------------------------------------------------------

  static Future<bool> isEnabled() async =>
      (await SharedPreferences.getInstance()).getBool(_prefKey) ?? false;

  static Future<void> setEnabled(bool v) async {
    await (await SharedPreferences.getInstance()).setBool(_prefKey, v);
    _log.i('[LockscreenPrivacy] set to $v');
  }

  // -- Visibility helper -------------------------------------------------------

  /// Returns [NotificationVisibility] based on the user pref.
  static Future<NotificationVisibility> getVisibility() async {
    final enabled = await isEnabled();
    return enabled
        ? NotificationVisibility.private
        : NotificationVisibility.public;
  }

  /// Returns a [AndroidNotificationDetails.publicNotification] to use
  /// when lockscreen privacy mode is active.
  /// Pass null to the caller when the mode is off.
  static Future<AndroidNotificationDetails?> buildPublicDetails({
    required String channelId,
  }) async {
    final enabled = await isEnabled();
    if (!enabled) return null;
    return AndroidNotificationDetails(
      channelId,
      _publicTitle,
      channelDescription: 'Pariyojana privacy-safe notification',
      importance: Importance.defaultImportance,
      priority:   Priority.defaultPriority,
      visibility: NotificationVisibility.public,
    );
  }

  // -- AndroidNotificationDetails patcher -------------------------------------

  /// Given a full [AndroidNotificationDetails], returns a copy with
  /// lockscreen visibility applied if the pref is on.
  ///
  /// Call this in NotificationService before every plugin.show() call.
  static Future<AndroidNotificationDetails> applyVisibility(
    AndroidNotificationDetails details,
  ) async {
    final enabled = await isEnabled();
    if (!enabled) return details;

    // rebuild with private visibility
    return AndroidNotificationDetails(
      details.channelId,
      details.channelName,
      channelDescription:  details.channelDescription,
      importance:          details.importance,
      priority:            details.priority,
      visibility:          NotificationVisibility.private,
      icon:                details.icon,
      color:               details.color,
      playSound:           details.playSound,
      sound:               details.sound,
      enableVibration:     details.enableVibration,
      vibrationPattern:    details.vibrationPattern,
      enableLights:        details.enableLights,
      ledColor:            details.ledColor,
      actions:             details.actions,
      styleInformation:    details.styleInformation,
      autoCancel:          details.autoCancel,
      ongoing:             details.ongoing,
      channelShowBadge:    details.channelShowBadge,
      showProgress:        details.showProgress,
      maxProgress:         details.maxProgress,
      progress:            details.progress,
      category:            details.category,
      fullScreenIntent:    details.fullScreenIntent,
    );
  }
}
