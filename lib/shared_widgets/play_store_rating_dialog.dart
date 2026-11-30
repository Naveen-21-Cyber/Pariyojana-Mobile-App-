import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/haptics/haptic_service.dart';
import '../core/review/review_service.dart';
import 'app_lottie.dart';
import 'velvet_snack_bar.dart';

/// Interactive 5-star rating dialog featuring the 5stars Lottie animation.
/// Automatically prompts every 10 days until the user rates 5 stars.
class PlayStoreRatingDialog extends StatefulWidget {
  const PlayStoreRatingDialog({super.key});

  static const String keyHasRated5Star = 'pref_has_rated_5_star';
  static const String keyLastRatePromptTime = 'pref_last_rate_prompt_timestamp';

  static Future<void> show(BuildContext context) async {
    await showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => const PlayStoreRatingDialog(),
    );
  }

  /// Checks if 10 days have elapsed since last rating prompt and user hasn't rated 5 stars yet.
  static Future<void> checkAndShowEvery10Days(BuildContext context) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final hasRated5Star = prefs.getBool(keyHasRated5Star) ?? false;
      if (hasRated5Star) return; // User already gave 5 stars, do not prompt again.

      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final lastPromptMs = prefs.getInt(keyLastRatePromptTime);

      if (lastPromptMs == null) {
        // Initial recording: set timestamp so we prompt after 10 days from first install/session
        await prefs.setInt(keyLastRatePromptTime, nowMs);
        return;
      }

      final daysSinceLast = DateTime.now()
          .difference(DateTime.fromMillisecondsSinceEpoch(lastPromptMs))
          .inDays;

      if (daysSinceLast >= 10 && context.mounted) {
        await show(context);
      }
    } catch (_) {}
  }

  @override
  State<PlayStoreRatingDialog> createState() => _PlayStoreRatingDialogState();
}

class _PlayStoreRatingDialogState extends State<PlayStoreRatingDialog> {
  int _selectedStars = 5;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 380),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF0F172A) : Colors.white,
          borderRadius: BorderRadius.circular(32),
          border: Border.all(
            color: isDark ? Colors.white.withValues(alpha: 0.12) : const Color(0xFFE2E8F0),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.6 : 0.15),
              blurRadius: 32,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(32),
          child: Stack(
            children: [
              // Hairline highlight
              Positioned(
                top: 0,
                left: 32,
                right: 32,
                height: 1.5,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Colors.transparent,
                        Colors.amber.withValues(alpha: isDark ? 0.5 : 0.8),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 20, 22, 22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Close button
                    Align(
                      alignment: Alignment.topRight,
                      child: GestureDetector(
                        onTap: () => Navigator.of(context).pop(),
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.close_rounded,
                            size: 18,
                            color: isDark ? Colors.white70 : const Color(0xFF64748B),
                          ),
                        ),
                      ),
                    ),

                    // 5-Star Lottie Animation Burst
                    SizedBox(
                      height: 96,
                      child: Center(
                        child: AppLottie.fiveStars(size: 96, repeat: true),
                      ),
                    ),

                    const SizedBox(height: 10),

                    // Title
                    Text(
                      'Enjoying Pariyojana? ⭐',
                      style: GoogleFonts.ubuntu(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: isDark ? const Color(0xFFF8FAFC) : const Color(0xFF1E293B),
                        letterSpacing: -0.3,
                      ),
                      textAlign: TextAlign.center,
                    ),

                    const SizedBox(height: 6),

                    // Subtitle
                    Text(
                      'Your review keeps Pariyojana 100% sovereign, private, and ad-free. It takes just 5 seconds!',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.ubuntu(
                        fontSize: 12.5,
                        height: 1.4,
                        color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                      ),
                    ),

                    const SizedBox(height: 16),

                    // Interactive Star Selector
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(5, (index) {
                        final starNumber = index + 1;
                        final isFilled = starNumber <= _selectedStars;
                        return GestureDetector(
                          onTap: () {
                            HapticService().selectionClick();
                            setState(() => _selectedStars = starNumber);
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Icon(
                              isFilled ? Icons.star_rounded : Icons.star_border_rounded,
                              size: 38,
                              color: isFilled ? Colors.amber : (isDark ? Colors.white24 : const Color(0xFFCBD5E1)),
                            ),
                          ),
                        );
                      }),
                    ),

                    const SizedBox(height: 20),

                    // Rate Button
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.amber.shade600,
                          foregroundColor: Colors.black87,
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          elevation: 3,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        onPressed: () async {
                          await HapticService().heavyImpact();
                          try {
                            final prefs = await SharedPreferences.getInstance();
                            await prefs.setInt(PlayStoreRatingDialog.keyLastRatePromptTime, DateTime.now().millisecondsSinceEpoch);
                            if (_selectedStars == 5) {
                              await prefs.setBool(PlayStoreRatingDialog.keyHasRated5Star, true);
                            }
                          } catch (_) {}
                          if (!context.mounted) return;
                          Navigator.of(context).pop();
                          await ReviewService.openStoreListing();
                          if (context.mounted) {
                            VelvetSnackBar.showSuccess(
                              context,
                              'Thank you so much for your support!',
                            );
                          }
                        },
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.open_in_new_rounded, size: 18),
                            const SizedBox(width: 8),
                            Text(
                              'Rate $_selectedStars Stars on Google Play ⭐',
                              style: GoogleFonts.ubuntu(
                                fontSize: 13.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 8),

                    // Maybe Later Button
                    TextButton(
                      onPressed: () async {
                        await HapticService().lightTap();
                        try {
                          final prefs = await SharedPreferences.getInstance();
                          await prefs.setInt(PlayStoreRatingDialog.keyLastRatePromptTime, DateTime.now().millisecondsSinceEpoch);
                        } catch (_) {}
                        if (context.mounted) Navigator.of(context).pop();
                      },
                      style: TextButton.styleFrom(
                        foregroundColor: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                      ),
                      child: Text(
                        'Maybe Later',
                        style: GoogleFonts.ubuntu(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
