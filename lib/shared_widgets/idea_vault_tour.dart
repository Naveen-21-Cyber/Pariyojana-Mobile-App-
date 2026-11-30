import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/theme/velvet_colors.dart';
import 'professional_icon.dart';

/// Gamified first-run coach-mark tour for Idea Vault.
class IdeaVaultTour {
  static const _key = 'pariyojana_idea_vault_tour_v2';

  static Future<void> showIfNeeded(BuildContext context, {String? userName}) async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_key) == true) return;
    await prefs.setBool(_key, true);
    if (!context.mounted) return;
    await showDialog(
      context: context,
      useRootNavigator: true,
      barrierDismissible: false,
      barrierColor: Colors.black.withValues(alpha: 0.75),
      builder: (_) => _TourDialog(userName: userName),
    );
  }

  static Future<void> showManual(BuildContext context, {String? userName}) async {
    await showDialog(
      context: context,
      useRootNavigator: true,
      barrierDismissible: false,
      barrierColor: Colors.black.withValues(alpha: 0.75),
      builder: (_) => _TourDialog(userName: userName),
    );
  }
}

class _TourDialog extends StatefulWidget {
  const _TourDialog({this.userName});
  final String? userName;
  @override
  State<_TourDialog> createState() => _TourDialogState();
}

class _TourDialogState extends State<_TourDialog>
    with SingleTickerProviderStateMixin {
  int _step = 0;
  late AnimationController _pulse;
  late List<_TourStep> _steps;

  @override
  void initState() {
    super.initState();
    final name = (widget.userName?.trim().isNotEmpty == true) ? widget.userName! : null;
    final welcomeTitle = name != null ? 'Welcome, $name!' : 'Welcome to Idea Vault!';
    _steps = [
    _TourStep(
      emoji: 'IDEA',
      badge: 'LEVEL 1',
      badgeColor: const Color(0xFF6C63FF),
      title: welcomeTitle,
      body: 'Your personal encrypted idea capture space.\n\nEvery fleeting thought, breakthrough, or spark lives here — stored only on your device.',
      tip: 'Tap the + button or speak to capture an idea instantly.',
      cta: 'Got it → Start Tour',
    ),
    const _TourStep(
      emoji: 'SWIPE',
      badge: 'LEVEL 2',
      badgeColor: Color(0xFFFF6B6B),
      title: 'Swipe Left to Delete',
      body: 'On any idea card, **swipe left** and a red Delete button appears.\n\nTap it to permanently remove the idea.',
      tip: 'Deleted ideas are gone forever — no cloud backup by default.',
      cta: 'Next →',
    ),
    const _TourStep(
      emoji: 'GO',
      badge: 'LEVEL 3',
      badgeColor: Color(0xFF4ECDC4),
      title: 'Long-Press to Promote',
      body: '**Hold down** any idea card for 1 second.\n\nA menu appears — choose Promote to **Project**, **Research**, or **Job**.',
      tip: 'Promoting converts the idea into a fully tracked item without losing it.',
      cta: 'Next →',
    ),
    const _TourStep(
      emoji: 'TAG',
      badge: 'LEVEL 4',
      badgeColor: Color(0xFFFFBE0B),
      title: 'Filter by Category',
      body: 'Use the filter chips at the top to view only **General**, **Project**, **Research**, or **Job** ideas.\n\nTap **All** to see everything.',
      tip: 'When saving, pick the category that best fits — it helps filtering later.',
      cta: 'Next →',
    ),
    const _TourStep(
      emoji: 'LOCK',
      badge: 'LEVEL 5 — BOSS',
      badgeColor: Color(0xFFFF006E),
      title: 'Biometric Secret Vault',
      body: 'Some ideas are too sensitive.\n\nTap the lock icon to move an idea into the **Biometric Vault** — fingerprint protected.',
      tip: 'Secret ideas never appear in the main list. Only you can unlock them.',
      cta: 'Finish Tour',
    ),
    ];
    _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))
      ..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  void _next() {
    HapticFeedback.selectionClick();
    if (_step >= _steps.length - 1) {
      Navigator.of(context).pop();
    } else {
      setState(() => _step++);
    }
  }

  @override
  Widget build(BuildContext context) {
    final step = _steps[_step];
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final progress = (_step + 1) / _steps.length;

    return Center(
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        transitionBuilder: (child, anim) => FadeTransition(
          opacity: anim,
          child: SlideTransition(
            position: Tween<Offset>(begin: const Offset(0.06, 0), end: Offset.zero)
                .animate(CurvedAnimation(parent: anim, curve: Curves.easeOut)),
            child: child,
          ),
        ),
        child: _buildCard(step, isDark, progress, key: ValueKey(_step)),
      ),
    );
  }

  Widget _buildCard(_TourStep step, bool isDark, double progress, {Key? key}) {
    return Material(
      key: key,
      color: Colors.transparent,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 22),
        constraints: const BoxConstraints(maxWidth: 400),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF0F1729) : const Color(0xFFFFFBF7),
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: step.badgeColor.withValues(alpha: 0.7), width: 2),
          boxShadow: [
            BoxShadow(color: step.badgeColor.withValues(alpha: 0.3), blurRadius: 32, spreadRadius: 2),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Progress bar
            ClipRRect(
              borderRadius: const BorderRadius.only(topLeft: Radius.circular(26), topRight: Radius.circular(26)),
              child: LinearProgressIndicator(
                value: progress, minHeight: 4,
                backgroundColor: isDark ? Colors.white12 : Colors.black12,
                color: step.badgeColor,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 20, 22, 20),
              child: Column(
                children: [
                  // Level badge
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    decoration: BoxDecoration(
                      color: step.badgeColor.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: step.badgeColor.withValues(alpha: 0.6)),
                    ),
                    child: Text(step.badge,
                        style: GoogleFonts.ubuntu(
                            fontSize: 10, fontWeight: FontWeight.w900,
                            letterSpacing: 1.2, color: step.badgeColor)),
                  ),
                  const SizedBox(height: 14),

                  // Pulsing emoji
                  AnimatedBuilder(
                    animation: _pulse,
                    builder: (_, __) => Container(
                      width: 76, height: 76,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        boxShadow: [BoxShadow(
                          color: step.badgeColor.withValues(alpha: 0.38 * _pulse.value),
                          blurRadius: 28, spreadRadius: 6,
                        )],
                      ),
                      child: Center(child: ProfessionalIcon(step.emoji, size: 40)),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Title
                  Text(step.title,
                      style: GoogleFonts.ubuntu(
                          fontSize: 19, fontWeight: FontWeight.bold,
                          color: isDark ? const Color(0xFFE2E8F0) : VelvetColors.cocoa),
                      textAlign: TextAlign.center),
                  const SizedBox(height: 10),

                  // Rich body
                  _RichBody(body: step.body, isDark: isDark),
                  const SizedBox(height: 14),

                  // Tip chip
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: step.badgeColor.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: step.badgeColor.withValues(alpha: 0.35)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const ProfessionalIcon('IDEA', size: 14),
                        const SizedBox(width: 8),
                        Expanded(child: Text(step.tip,
                            style: TextStyle(fontSize: 11.5, height: 1.4,
                                color: isDark ? const Color(0xFF94A3B8) : VelvetColors.cocoa.withValues(alpha: 0.75)))),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  // Step dots
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(_steps.length, (i) => AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: i == _step ? 18 : 6,
                      height: 6,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(3),
                        color: i == _step ? step.badgeColor : (isDark ? Colors.white24 : Colors.black26),
                      ),
                    )),
                  ),
                  const SizedBox(height: 16),


                  // CTA button
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _next,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: step.badgeColor,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        elevation: 4,
                      ),
                      child: Text(step.cta, style: GoogleFonts.ubuntu(fontWeight: FontWeight.bold, fontSize: 14)),
                    ),
                  ),

                  // Skip
                  if (_step < _steps.length - 1)
                    TextButton(
                      onPressed: () { HapticFeedback.lightImpact(); Navigator.of(context).pop(); },
                      child: Text('Skip tour', style: TextStyle(fontSize: 12,
                          color: isDark ? Colors.white38 : Colors.black38)),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RichBody extends StatelessWidget {
  const _RichBody({required this.body, required this.isDark});
  final String body;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final parts = body.split('**');
    final spans = <TextSpan>[];
    for (var i = 0; i < parts.length; i++) {
      spans.add(TextSpan(
        text: parts[i],
        style: TextStyle(
          fontWeight: i.isOdd ? FontWeight.bold : FontWeight.normal,
          color: i.isOdd
              ? (isDark ? const Color(0xFFE2E8F0) : VelvetColors.cocoa)
              : (isDark ? const Color(0xFF94A3B8) : VelvetColors.cocoa.withValues(alpha: 0.80)),
        ),
      ));
    }
    return RichText(
      textAlign: TextAlign.center,
      text: TextSpan(style: const TextStyle(fontSize: 13.5, height: 1.5), children: spans),
    );
  }
}

class _TourStep {
  const _TourStep({required this.emoji, required this.badge, required this.badgeColor,
      required this.title, required this.body, required this.tip, required this.cta});
  final String emoji;
  final String badge;
  final Color badgeColor;
  final String title;
  final String body;
  final String tip;
  final String cta;
}
