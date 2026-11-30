import 'package:in_app_review/in_app_review.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

/// Manages the 5-star rating prompt.
///
/// Rules:
/// - Never shown more than once every 30 days.
/// - Only shown after the user has done ≥3 meaningful actions (incremented by callers).
/// - "Not Now" dismisses for the current period — no aggressive re-prompting.
/// - Use [ReviewService.recordAction] after any meaningful user action (add idea, add project, etc).
/// - Use [ReviewService.requestReviewIfEligible] after a natural exit point (e.g. drawer close, tab switch).
class ReviewService {
  static const _keyLastAsked = 'pariyojana_review_last_asked_ms';
  static const _keyActionCount = 'pariyojana_review_action_count';
  static const _keyNeverAsk = 'pariyojana_review_never_ask';

  static const int _minActions = 3;
  static const int _minDaysBetween = 30;

  /// Call after any meaningful user action: adding an idea, project, job, or paper.
  static Future<void> recordAction() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_keyNeverAsk) == true) return;
    final count = (prefs.getInt(_keyActionCount) ?? 0) + 1;
    await prefs.setInt(_keyActionCount, count);
  }

  /// Returns true if the prompt should be shown, and resets the cooldown timer.
  static Future<bool> isEligible() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_keyNeverAsk) == true) return false;

    final count = prefs.getInt(_keyActionCount) ?? 0;
    if (count < _minActions) return false;

    final lastMs = prefs.getInt(_keyLastAsked) ?? 0;
    final daysSince = DateTime.now().difference(
      DateTime.fromMillisecondsSinceEpoch(lastMs),
    ).inDays;

    return daysSince >= _minDaysBetween;
  }

  /// Attempts to show the native in-app review dialog.
  /// Falls back gracefully if the platform or availability check fails.
  static Future<void> requestReviewIfEligible() async {
    if (!await isEligible()) return;
    final inAppReview = InAppReview.instance;
    try {
      final available = await inAppReview.isAvailable();
      if (available) {
        await inAppReview.requestReview();
        final prefs = await SharedPreferences.getInstance();
        await prefs.setInt(_keyLastAsked, DateTime.now().millisecondsSinceEpoch);
        await prefs.setInt(_keyActionCount, 0); // reset counter after ask
      } else {
        await openStoreListing();
        final prefs = await SharedPreferences.getInstance();
        await prefs.setInt(_keyLastAsked, DateTime.now().millisecondsSinceEpoch);
        await prefs.setInt(_keyActionCount, 0);
      }
    } catch (_) {
      // Platform unavailable or rate-limited by OS — silently skip.
    }
  }

  static const String playStorePackageId = 'com.navii.pariyojana';
  static const String playStoreMarketUri = 'market://details?id=$playStorePackageId';
  static const String playStoreWebUrl = 'https://play.google.com/store/apps/details?id=$playStorePackageId';

  /// Opens the Play Store listing directly for manual rating.
  /// Tries the native InAppReview store listing, then market:// URI scheme,
  /// and finally falls back to the canonical Google Play web redirect.
  static Future<void> openStoreListing() async {
    // 1. Try InAppReview instance
    try {
      final inAppReview = InAppReview.instance;
      if (await inAppReview.isAvailable()) {
        await inAppReview.openStoreListing(appStoreId: playStorePackageId);
        return;
      }
    } catch (_) {}

    // 2. Direct Android market:// protocol into Google Play Store app
    try {
      final marketUri = Uri.parse(playStoreMarketUri);
      if (await canLaunchUrl(marketUri)) {
        await launchUrl(marketUri, mode: LaunchMode.externalApplication);
        return;
      }
    } catch (_) {}

    // 3. Canonical Play Store HTTPS Web URL
    try {
      final webUri = Uri.parse(playStoreWebUrl);
      await launchUrl(webUri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }
}

