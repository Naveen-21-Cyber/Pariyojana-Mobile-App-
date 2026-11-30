import 'package:flutter/services.dart';
import 'package:logger/logger.dart';

/// Platform bridge for Android system integration:
/// - Quick Settings Tile addition prompt (Android 13+ / StatusBarManager)
/// - Dynamic App Shortcuts synchronization (Android 7.1+ / ShortcutManager)
class SystemIntegrationService {
  static final _log = Logger();
  static const _channel = MethodChannel('com.navii.pariyojana/system');

  /// Requests the Android OS to display the native prompt to add the
  /// "Quick Capture" tile to the Quick Settings panel.
  ///
  /// Returns:
  /// - 'requested': System prompt presented to user (Android 13+)
  /// - 'manual_only': Android version < 13, user must add manually
  /// - 'error': Failed or not supported
  static Future<String> requestAddQuickSettingsTile() async {
    try {
      final res = await _channel.invokeMethod<String>('requestAddQuickCaptureTile');
      _log.i('[SystemIntegration] requestAddQuickCaptureTile: $res');
      return res ?? 'manual_only';
    } catch (e) {
      _log.w('[SystemIntegration] requestAddQuickCaptureTile error: $e');
      return 'manual_only';
    }
  }

  /// Pushes current dynamic shortcuts to the launcher (Quick Capture, Streak, Projects).
  static Future<bool> syncDynamicShortcuts({int streakDays = 0}) async {
    try {
      final res = await _channel.invokeMethod<bool>(
        'syncShortcuts',
        {'streakDays': streakDays},
      );
      _log.i('[SystemIntegration] syncDynamicShortcuts: $res (streak=$streakDays)');
      return res ?? false;
    } catch (e) {
      _log.w('[SystemIntegration] syncDynamicShortcuts error: $e');
      return false;
    }
  }
}
