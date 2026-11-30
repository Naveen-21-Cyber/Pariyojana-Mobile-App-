import 'package:flutter/material.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import '../security/security_sanitizer.dart';

/// Privacy-preserving Crashlytics diagnostic service.
///
/// Designed strictly for application stability, rendering diagnostics, and crash prevention.
/// Adheres to NIST SP 800-61, OWASP Mobile Security (M9 - Reverse Engineering / Telemetry leakage),
/// and zero-PII policies:
/// - Never collects usernames, emails, passwords, auth tokens, note content, or IP addresses.
/// - Redacts all API keys, bearer tokens, and secrets before forwarding to telemetry.
/// - Captures essential technical context (screen DP, text scale factor, orientation, theme mode)
///   to diagnose manufacturer-specific accessibility/layout assertions (e.g., Realme Android 13).
class CrashlyticsService {
  CrashlyticsService._();
  static final CrashlyticsService instance = CrashlyticsService._();

  static const int _maxBreadcrumbLength = 256;

  /// Logs a sanitized breadcrumb to the Crashlytics session trail.
  void logBreadcrumb(String message) {
    try {
      final sanitized = SecuritySanitizer.redactSensitiveData(message);
      final truncated = sanitized.length > _maxBreadcrumbLength
          ? '${sanitized.substring(0, _maxBreadcrumbLength)}...'
          : sanitized;
      FirebaseCrashlytics.instance.log('[Velvet] $truncated');
    } catch (_) {}
  }

  /// Sets a safe, non-PII custom diagnostic key.
  void setCustomKey(String key, Object value) {
    try {
      if (value is String) {
        final sanitized = SecuritySanitizer.redactSensitiveData(value);
        FirebaseCrashlytics.instance.setCustomKey(key, sanitized);
      } else if (value is num || value is bool) {
        FirebaseCrashlytics.instance.setCustomKey(key, value);
      } else {
        FirebaseCrashlytics.instance.setCustomKey(key, value.toString());
      }
    } catch (_) {}
  }

  /// Sets technical display & accessibility context (critical for diagnosing text scaling
  /// and TalkBack/Semantics assertion errors on Android 13/Realme devices).
  void recordTechnicalContext({
    required double textScaleFactor,
    required Size screenSize,
    required Brightness brightness,
    required Orientation orientation,
    double? devicePixelRatio,
  }) {
    try {
      setCustomKey('text_scale_factor', textScaleFactor.toStringAsFixed(2));
      setCustomKey('screen_width_dp', screenSize.width.round());
      setCustomKey('screen_height_dp', screenSize.height.round());
      setCustomKey('device_orientation', orientation.name);
      setCustomKey('brightness_mode', brightness.name);
      if (devicePixelRatio != null) {
        setCustomKey('device_pixel_ratio', devicePixelRatio.toStringAsFixed(2));
      }
    } catch (_) {}
  }

  /// Sanitized error recording with benign font network suppression.
  void recordSafeError(
    Object error,
    StackTrace? stack, {
    bool fatal = false,
    String? reason,
  }) {
    try {
      if (isBenignFontNetworkError(error)) {
        debugPrint('[CrashlyticsService] Suppressed benign font network error: $error');
        return;
      }
      final cleanMsg = SecuritySanitizer.sanitizeErrorMessage(error);
      final sanitizedReason = reason != null ? SecuritySanitizer.redactSensitiveData(reason) : null;
      FirebaseCrashlytics.instance.recordError(
        cleanMsg,
        stack,
        fatal: fatal,
        reason: sanitizedReason,
      );
    } catch (_) {}
  }

  /// Identifies expected, non-fatal background font fetch failures (offline/transient timeouts).
  static bool isBenignFontNetworkError(Object error) {
    final errStr = error.toString().toLowerCase();
    return errStr.contains('fonts.gstatic.com') ||
        errStr.contains('google_fonts') ||
        errStr.contains('googlefonts') ||
        errStr.contains('allowruntimefetching') ||
        errStr.contains('jetbrainsmono') ||
        errStr.contains('socketexception') ||
        errStr.contains('clientexception') ||
        errStr.contains('_httpfetchfontandsavetodevice') ||
        errStr.contains('failed host lookup') ||
        errStr.contains('failed to load font');
  }
}

