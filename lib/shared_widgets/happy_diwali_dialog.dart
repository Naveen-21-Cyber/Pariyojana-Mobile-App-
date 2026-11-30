import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/theme/velvet_colors.dart';
import 'whats_new_dialog.dart';

class HappyDiwaliDialog extends StatelessWidget {
  const HappyDiwaliDialog({super.key, this.showWhatsNewAfter = false});

  final bool showWhatsNewAfter;

  static const String _seenKey = 'pariyojana_diwali_2026_seen';

  static bool get isDiwaliActive => false;

  static Future<void> show(
    BuildContext context, {
    bool showWhatsNewAfter = false,
  }) async {
    await showDialog<void>(
      context: context,
      builder: (_) => HappyDiwaliDialog(showWhatsNewAfter: showWhatsNewAfter),
    );
    if (showWhatsNewAfter && context.mounted) {
      await WhatsNewDialog.show(context,
          isManualTrigger: false, showDiwaliAfter: false);
    }
  }

  static Future<void> showManual(BuildContext context) async {
    await show(context, showWhatsNewAfter: false);
  }

  static Future<bool> showIfNeeded(
    BuildContext context, {
    bool showWhatsNewAfter = true,
  }) async {
    if (!isDiwaliActive) return false;
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_seenKey) == true) return false;
    await prefs.setBool(_seenKey, true);
    if (!context.mounted) return false;
    await show(context, showWhatsNewAfter: showWhatsNewAfter);
    return true;
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: VelvetColors.surface(context),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: const Color(0xFFF59E0B).withValues(alpha: 0.5),
            width: 1.4,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: const Color(0xFFF59E0B).withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.local_fire_department_rounded,
                color: Color(0xFFF59E0B),
                size: 28,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Happy Diwali & Deepawali',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: VelvetColors.textPrimary(context),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Wishing you clarity, focus, and radiant progress across your ideas, research, and career.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12.5,
                height: 1.4,
                color: VelvetColors.textSecondary(context),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFF59E0B),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Continue'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
