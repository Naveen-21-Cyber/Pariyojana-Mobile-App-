import 'dart:convert';
import 'package:logger/logger.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Lightweight, persistent diagnostic logger for notification events,
/// background WorkManager execution, and alarm scheduling.
///
/// Keeps the last 100 events in memory and SharedPreferences so both the user
/// and developers can diagnose why notifications did or did not fire.
class NotificationLogger {
  static final _consoleLogger = Logger();
  static const String _prefKey = 'pariyojana_notification_diagnostics_log';
  static const int _maxLogs = 100;
  static final List<NotificationLogEntry> _memoryBuffer = [];
  static bool _loaded = false;

  static Future<void> _ensureLoaded() async {
    if (_loaded) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw) as List<dynamic>;
        _memoryBuffer.clear();
        for (final item in decoded) {
          if (item is Map<String, dynamic>) {
            _memoryBuffer.add(NotificationLogEntry.fromJson(item));
          }
        }
      }
      _loaded = true;
    } catch (_) {
      _loaded = true;
    }
  }

  /// Appends a new timestamped notification log entry.
  static Future<void> log(
    String tag,
    String message, {
    String level = 'INFO',
    dynamic error,
  }) async {
    final now = DateTime.now();
    final entry = NotificationLogEntry(
      timestamp: now,
      tag: tag,
      level: level,
      message: error != null ? '$message | Error: $error' : message,
    );

    // 1. Output to console / logcat
    final formatted = '[$level] [$tag] $message';
    if (level == 'ERROR') {
      _consoleLogger.e(formatted, error: error);
    } else if (level == 'WARN') {
      _consoleLogger.w(formatted);
    } else {
      _consoleLogger.i(formatted);
    }

    // 2. Add to in-memory circular buffer
    await _ensureLoaded();
    _memoryBuffer.insert(0, entry);
    if (_memoryBuffer.length > _maxLogs) {
      _memoryBuffer.removeRange(_maxLogs, _memoryBuffer.length);
    }

    // 3. Persist to SharedPreferences
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(_memoryBuffer.map((e) => e.toJson()).toList());
      await prefs.setString(_prefKey, encoded);
    } catch (_) {}
  }

  /// Returns all stored log entries, newest first.
  static Future<List<NotificationLogEntry>> getLogs() async {
    await _ensureLoaded();
    return List.unmodifiable(_memoryBuffer);
  }

  /// Clears stored notification diagnostic logs.
  static Future<void> clear() async {
    _memoryBuffer.clear();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_prefKey);
    } catch (_) {}
  }

  /// Exports all logs as a clean plaintext string for user copying or bug reporting.
  static Future<String> exportAsText() async {
    final logs = await getLogs();
    if (logs.isEmpty) {
      return 'No notification log entries recorded yet.';
    }
    final buffer = StringBuffer();
    buffer.writeln('=== PARIYOJANA NOTIFICATION DIAGNOSTICS LOG ===');
    buffer.writeln('Generated: ${DateTime.now().toIso8601String()}');
    buffer.writeln('Total Entries: ${logs.length}');
    buffer.writeln('--------------------------------------------------');
    for (final log in logs) {
      buffer.writeln(log.toFormattedString());
    }
    buffer.writeln('==================================================');
    return buffer.toString();
  }
}

class NotificationLogEntry {
  final DateTime timestamp;
  final String tag;
  final String level;
  final String message;

  const NotificationLogEntry({
    required this.timestamp,
    required this.tag,
    required this.level,
    required this.message,
  });

  Map<String, dynamic> toJson() => {
        'timestamp': timestamp.toIso8601String(),
        'tag': tag,
        'level': level,
        'message': message,
      };

  factory NotificationLogEntry.fromJson(Map<String, dynamic> json) =>
      NotificationLogEntry(
        timestamp: DateTime.tryParse(json['timestamp'] as String? ?? '') ??
            DateTime.now(),
        tag: json['tag'] as String? ?? 'General',
        level: json['level'] as String? ?? 'INFO',
        message: json['message'] as String? ?? '',
      );

  String toFormattedString() {
    final timeStr =
        '${timestamp.hour.toString().padLeft(2, '0')}:${timestamp.minute.toString().padLeft(2, '0')}:${timestamp.second.toString().padLeft(2, '0')}';
    return '$timeStr [$level] [$tag] $message';
  }
}

