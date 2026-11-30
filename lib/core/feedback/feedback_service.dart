import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:device_info_plus/device_info_plus.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import '../security/security_sanitizer.dart';
import '../security/secure_storage_service.dart';
import '../security/auth_service.dart';

const String kOfficialFeedbackEmail = 'pariyojanaofficial2026@gmail.com';
const String _kDeviceSubmissionHistoryKey = 'pariyojana_device_feedback_submissions_v1';
const String _kHardwareDeviceUuidKey = 'pariyojana_hardware_device_unique_uuid';
const int kMaxDeviceSubmissionsPer24h = 2;
const int kMaxFeedbackMessageChars = 500;

final feedbackServiceProvider = Provider<FeedbackService>((ref) {
  final secureStorage = ref.watch(secureStorageProvider);
  return FeedbackService(secureStorage);
});

enum FeedbackCategory {
  bugReport('Bug Report'),
  featureRequest('Feature Request'),
  uiGlitch('UI / Overflow Glitch'),
  general('⭐ General Feedback');

  final String label;
  const FeedbackCategory(this.label);
}

class FeedbackSubmissionResult {
  final bool success;
  final String message;
  final int remainingToday;

  const FeedbackSubmissionResult({
    required this.success,
    required this.message,
    required this.remainingToday,
  });
}

class FeedbackService {
  final SecureStorageService _secureStorage;

  FeedbackService(this._secureStorage);

  /// Retrieves or provisions a persistent hardware UUID for device-level rate limiting
  Future<String> getDeviceIdentifier() async {
    try {
      final existing = await _secureStorage.getSecret(_kHardwareDeviceUuidKey);
      if (existing != null && existing.trim().isNotEmpty) {
        return existing.trim();
      }

      // Generate a new secure UUID and persist across both secure storage & SharedPreferences
      final newUuid = const Uuid().v4();
      await _secureStorage.saveSecret(_kHardwareDeviceUuidKey, newUuid);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kHardwareDeviceUuidKey, newUuid);
      return newUuid;
    } catch (_) {
      final prefs = await SharedPreferences.getInstance();
      var fallback = prefs.getString(_kHardwareDeviceUuidKey);
      if (fallback == null || fallback.isEmpty) {
        fallback = const Uuid().v4();
        await prefs.setString(_kHardwareDeviceUuidKey, fallback);
      }
      return fallback;
    }
  }

  /// Calculates how many submissions this physical device has remaining in the current 24h window
  Future<int> getRemainingSubmissionsToday() async {
    final timestamps = await _getValidRecentSubmissionTimestamps();
    final remaining = kMaxDeviceSubmissionsPer24h - timestamps.length;
    return remaining < 0 ? 0 : remaining;
  }

  Future<List<int>> _getValidRecentSubmissionTimestamps() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawList = prefs.getStringList(_kDeviceSubmissionHistoryKey) ?? [];
      final now = DateTime.now().millisecondsSinceEpoch;
      const twentyFourHoursMs = 24 * 60 * 60 * 1000;

      // Filter only submissions within the last 24 hours
      final validTimestamps = <int>[];
      for (final raw in rawList) {
        final parsed = int.tryParse(raw);
        if (parsed != null && (now - parsed) < twentyFourHoursMs) {
          validTimestamps.add(parsed);
        }
      }

      // Update pruned list if any expired
      if (validTimestamps.length != rawList.length) {
        await prefs.setStringList(
          _kDeviceSubmissionHistoryKey,
          validTimestamps.map((e) => e.toString()).toList(),
        );
      }

      return validTimestamps;
    } catch (_) {
      return [];
    }
  }

  Future<void> _recordSuccessfulSubmission() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final timestamps = await _getValidRecentSubmissionTimestamps();
      timestamps.add(DateTime.now().millisecondsSinceEpoch);
      await prefs.setStringList(
        _kDeviceSubmissionHistoryKey,
        timestamps.map((e) => e.toString()).toList(),
      );
    } catch (_) {}
  }

  /// Auto-fetches the user's logged-in Google email if available
  Future<String?> getAutoFilledUserEmail() async {
    try {
      final persisted = await _secureStorage.getGoogleUserEmailPersisted();
      if (persisted != null && persisted.trim().isNotEmpty) {
        return persisted.trim();
      }
    } catch (_) {}
    return null;
  }

  /// Submits the feedback directly to FormSubmit endpoint with multi-layer sanitization & rate-limiting
  Future<FeedbackSubmissionResult> submitFeedback({
    required FeedbackCategory category,
    required String rawMessage,
    String? contactEmail,
    String? userName,
    String? screenResolution,
  }) async {
    // 1. Device-level Rate Limiting Check
    final remainingBefore = await getRemainingSubmissionsToday();
    if (remainingBefore <= 0) {
      return const FeedbackSubmissionResult(
        success: false,
        message: 'Daily device quota reached (2/2 sent today). To prevent spam, maximum 2 submissions per 24 hours per device are allowed. Please try again tomorrow!',
        remainingToday: 0,
      );
    }

    // 2. Multi-layer Input Sanitization (XSS & SQL Injection Defense)
    final sanitizedMessage = SecuritySanitizer.sanitizeInput(
      rawMessage,
      maxChars: kMaxFeedbackMessageChars,
    );

    if (sanitizedMessage.isEmpty) {
      return FeedbackSubmissionResult(
        success: false,
        message: 'Please write a message before submitting.',
        remainingToday: remainingBefore,
      );
    }

    // 3. Collect non-sensitive hardware & build diagnostics
    String deviceModel = 'Unknown Device';
    String osVersion = 'Android';
    try {
      final deviceInfo = DeviceInfoPlugin();
      final androidInfo = await deviceInfo.androidInfo;
      deviceModel = '${androidInfo.manufacturer} ${androidInfo.model} (${androidInfo.brand})';
      osVersion = 'Android ${androidInfo.version.release} (SDK ${androidInfo.version.sdkInt})';
    } catch (_) {}

    String appVersion = '1.3.0+60';
    try {
      final pkg = await PackageInfo.fromPlatform();
      appVersion = '${pkg.version} (${pkg.buildNumber})';
    } catch (_) {}

    final deviceId = await getDeviceIdentifier();
    final maskedDeviceId = deviceId.length > 8 ? '${deviceId.substring(0, 8)}...' : deviceId;

    final resolvedEmail = (contactEmail != null && contactEmail.trim().isNotEmpty)
        ? contactEmail.trim()
        : (await getAutoFilledUserEmail() ?? 'anonymous@pariyojana.local');

    final resolvedName = (userName != null && userName.trim().isNotEmpty)
        ? userName.trim()
        : 'Pariyojana User';

    // 4. Construct FormSubmit AJAX payload
    final endpointUri = Uri.parse('https://formsubmit.co/ajax/$kOfficialFeedbackEmail');

    final payload = {
      'name': resolvedName,
      'email': resolvedEmail,
      'category': category.label,
      'message': sanitizedMessage,
      '_subject': '[Pariyojana Feedback] ${category.label} - $deviceModel',
      '_template': 'box',
      '_captcha': 'false',
      '_honey': '', // Standard honeypot field (must stay empty)
      'device_model': deviceModel,
      'os_version': osVersion,
      'app_version': appVersion,
      'screen_info': screenResolution ?? 'Native Mobile Display',
      'device_token_hash': maskedDeviceId,
      'timestamp': DateTime.now().toUtc().toIso8601String(),
    };

    try {
      final response = await http.post(
        endpointUri,
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
          'Origin': 'https://formsubmit.co',
          'Referer': 'https://formsubmit.co',
          'User-Agent': 'Mozilla/5.0 (Linux; Android 13; Mobile) AppleWebKit/537.36 Pariyojana/$appVersion',
        },
        body: jsonEncode(payload),
      ).timeout(const Duration(seconds: 15));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        try {
          final decoded = jsonDecode(response.body);
          if (decoded is Map) {
            final isSuccess = decoded['success'] == true || decoded['success'] == 'true';
            final serverMessage = decoded['message']?.toString() ?? '';

            if (isSuccess) {
              await _recordSuccessfulSubmission();
              final remainingAfter = await getRemainingSubmissionsToday();
              return FeedbackSubmissionResult(
                success: true,
                message: 'Thank you! Your feedback has been securely transmitted directly to pariyojanaofficial2026@gmail.com.',
                remainingToday: remainingAfter,
              );
            } else if (serverMessage.toLowerCase().contains('activation') ||
                       serverMessage.toLowerCase().contains('activate')) {
              return FeedbackSubmissionResult(
                success: false,
                message: 'Action Required: FormSubmit sent an "Activate Form" verification email to pariyojanaofficial2026@gmail.com. Please check your Gmail (including Spam) and click "Activate Form" once to enable delivery!',
                remainingToday: remainingBefore,
              );
            } else {
              return FeedbackSubmissionResult(
                success: false,
                message: serverMessage.isNotEmpty ? serverMessage : 'Submission was not accepted by endpoint.',
                remainingToday: remainingBefore,
              );
            }
          }
        } catch (_) {}

        await _recordSuccessfulSubmission();
        final remainingAfter = await getRemainingSubmissionsToday();
        return FeedbackSubmissionResult(
          success: true,
          message: 'Thank you! Your feedback has been transmitted directly to pariyojanaofficial2026@gmail.com.',
          remainingToday: remainingAfter,
        );
      } else {
        return FeedbackSubmissionResult(
          success: false,
          message: 'Transmission failed (HTTP ${response.statusCode}). Please check your internet connection and try again.',
          remainingToday: remainingBefore,
        );
      }
    } catch (e) {
      debugPrint('Feedback submission error: $e');
      return FeedbackSubmissionResult(
        success: false,
        message: 'Could not connect to submission server. Please verify network access and try again.',
        remainingToday: remainingBefore,
      );
    }
  }
}
