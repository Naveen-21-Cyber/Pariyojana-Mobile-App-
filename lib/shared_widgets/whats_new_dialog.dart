import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../core/theme/velvet_colors.dart';
import '../core/haptics/haptic_service.dart';
import '../core/services/update_checker_service.dart';
import '../features/job_tracker/presentation/widgets/lpa_tax_calculator.dart';
import '../features/job_tracker/presentation/widgets/pdf_resume_matcher.dart';
import 'app_lottie.dart';
import 'app_spotlight_modal.dart';
import 'happy_diwali_dialog.dart';
import 'professional_icon.dart';

class _FeatureItemData {
  final String icon;
  final String title;
  final String shortTag;
  final String location;
  final String desc;
  final Color bgGradientStart;
  final Color bgGradientEnd;
  final String? route;

  const _FeatureItemData({
    required this.icon,
    required this.title,
    required this.shortTag,
    required this.location,
    required this.desc,
    required this.bgGradientStart,
    required this.bgGradientEnd,
    this.route,
  });
}

class WhatsNewDialog extends ConsumerStatefulWidget {
  const WhatsNewDialog({super.key, this.isManualTrigger = false});

  final bool isManualTrigger;

  static const String storageKey = 'pariyojana_last_seen_whats_new_version';
  static const String currentVersionKey = '1.3.0+60';
  static const String _currentVersionKey = currentVersionKey;

  /// Show the dialog automatically if the user has updated to a new version.
  static Future<bool> showIfNeeded(
    BuildContext context,
    WidgetRef ref, {
    bool showDiwaliAfter = true,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final lastSeen = prefs.getString(storageKey);
      String currentVersion = currentVersionKey;
      try {
        final packageInfo = await PackageInfo.fromPlatform();
        if (packageInfo.version.isNotEmpty) {
          final build = packageInfo.buildNumber.isNotEmpty ? '+${packageInfo.buildNumber}' : '';
          currentVersion = '${packageInfo.version}$build';
        }
      } catch (_) {}

      if (lastSeen == currentVersion) {
        return false; // Already seen this version's release notes
      }

      await prefs.setString(storageKey, currentVersion);
      if (!context.mounted) return false;

      await show(context, isManualTrigger: false, showDiwaliAfter: showDiwaliAfter);
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<void> showManual(BuildContext context) async {
    await show(context, isManualTrigger: true, showDiwaliAfter: false);
  }

  static Future<void> show(
    BuildContext context, {
    bool isManualTrigger = true,
    bool showDiwaliAfter = true,
  }) async {
    await showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => WhatsNewDialog(isManualTrigger: isManualTrigger),
    );
    if (showDiwaliAfter && context.mounted && HappyDiwaliDialog.isDiwaliActive) {
      await HappyDiwaliDialog.show(context, showWhatsNewAfter: false);
    }
  }

  @override
  ConsumerState<WhatsNewDialog> createState() => _WhatsNewDialogState();
}

class _WhatsNewDialogState extends ConsumerState<WhatsNewDialog>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animCtrl;
  final PageController _cardPageController = PageController();
  int _selectedStickerIndex = 0;

  static const List<_FeatureItemData> _features = [
    _FeatureItemData(
      icon: 'MIC',
      title: 'Voice TTS Idea Reminders',
      shortTag: 'Spoken Alarm Alerts',
      location: 'Idea Vault → Bell Reminder Icon',
      desc: 'Scheduled Idea Vault alarms now speak your reminder title and note aloud via native Android TTS—even when the screen is off.',
      bgGradientStart: Color(0xFFF97316),
      bgGradientEnd: Color(0xFFEA580C),
      route: '/ideas',
    ),
    _FeatureItemData(
      icon: 'DIYA',
      title: 'Navbar Live Diya Streak',
      shortTag: 'Green → Saffron Flame',
      location: 'Top Navigation Bar',
      desc: 'Ultra-compact animated Diya right in the top bar: emerald green until today\'s goal is logged, blazing orange once completed. Tap for streak calendar.',
      bgGradientStart: Color(0xFF10B981),
      bgGradientEnd: Color(0xFF059669),
      route: '/ideas',
    ),
    _FeatureItemData(
      icon: 'AI',
      title: 'Next-Gen BYOK AI Models',
      shortTag: 'GPT-6 · Claude 5.5 · Gemini 4',
      location: 'Settings → BYOK AI Keys',
      desc: 'Upgraded model roster and endpoints: GPT-6.2/6.1, Claude 5.5 / Fable 5.2, Gemini 4 with header auth, and HuggingFace Unified Router.',
      bgGradientStart: Color(0xFF8B5CF6),
      bgGradientEnd: Color(0xFF6D28D9),
      route: '/settings',
    ),
    _FeatureItemData(
      icon: 'SEC',
      title: 'Nov 2026 Security Hardening',
      shortTag: 'CWE-22 & TLS Audit',
      location: 'Settings Screen → Security Guard',
      desc: 'Hardened FilePicker DISPLAY_NAME traversal protection (CVE-2026-38093), strict deep-link bounds, API header keys, and trust-anchor auditing.',
      bgGradientStart: Color(0xFFEF4444),
      bgGradientEnd: Color(0xFFB91C1C),
      route: '/settings?section=security',
    ),
    _FeatureItemData(
      icon: 'FAST',
      title: 'Refined UI & Instant Biometrics',
      shortTag: 'Spacious Vault · Fast Unlock',
      location: 'Idea Vault & Biometric Lock',
      desc: 'Full-width Idea Capture composer, decluttered card footer actions, compact Digest/Blinky bar, and faster native biometric unlock prompt.',
      bgGradientStart: Color(0xFF3B82F6),
      bgGradientEnd: Color(0xFF1D4ED8),
      route: '/ideas',
    ),
  ];

  List<_FeatureItemData> get _activeFeatures => [
    ..._features,
    if (HappyDiwaliDialog.isDiwaliActive)
      const _FeatureItemData(
        icon: 'DIYA',
        title: 'Happy Diwali & Deepawali!',
        shortTag: 'Festival of Lights',
        location: 'Pariyojana Special Greeting',
        desc: 'Wishing you radiant joy, prosperity, wisdom, and triumphant success on this auspicious Festival of Lights! May your workspace and journey shine bright.',
        bgGradientStart: Color(0xFFF59E0B),
        bgGradientEnd: Color(0xFFD97706),
        route: '__diwali__',
      ),
  ];

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat();
  }

  @override
  void dispose() {
    _animCtrl.dispose();
    _cardPageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final haptic = ref.read(hapticServiceProvider);

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 400),
        decoration: BoxDecoration(
          color: VelvetColors.surface(context),
          borderRadius: BorderRadius.circular(36),
          border: Border.all(
            color: isDark ? Colors.white.withValues(alpha: 0.14) : const Color(0xFFE2E8F0),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.6 : 0.16),
              blurRadius: 36,
              spreadRadius: 2,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(36),
          child: Stack(
            children: [
              // ── Polish 1: Edge-Lit Specular Highlight Hairline ─────────────────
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
                        Colors.white.withValues(alpha: isDark ? 0.50 : 0.85),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
              SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Top close button & Badge Row
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                          decoration: BoxDecoration(
                            color: VelvetColors.coralPeach.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: VelvetColors.coralPeach.withValues(alpha: 0.4),
                              width: 1,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.auto_awesome_rounded, size: 12, color: VelvetColors.coralPeach),
                              const SizedBox(width: 5),
                              Text(
                                'NEW IN v1.3.0',
                                style: GoogleFonts.ubuntu(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  color: VelvetColors.coralPeach,
                                  letterSpacing: 0.6,
                                ),
                              ),
                            ],
                          ),
                        ),
                        GestureDetector(
                          onTap: () {
                            haptic.springSnap();
                            Navigator.of(context).pop();
                          },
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
                  ],
                ),

                const SizedBox(height: 10),

                // ── 2x3 Floating 3D Sticker Grid ──
                AnimatedBuilder(
                  animation: _animCtrl,
                  builder: (context, child) {
                    return SizedBox(
                      height: 160,
                      child: Stack(
                        clipBehavior: Clip.none,
                        alignment: Alignment.center,
                        children: [
                          for (int i = 0; i < _activeFeatures.length; i++)
                            _buildFloatingSticker(
                              index: i,
                              data: _activeFeatures[i],
                              isDark: isDark,
                              progress: _animCtrl.value,
                              haptic: haptic,
                            ),
                        ],
                      ),
                    );
                  },
                ),

                const SizedBox(height: 8),

                // ── Hero Title: What's New in this Update ──
                Text(
                  'What\'s New in this Update',
                  style: GoogleFonts.ubuntu(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: isDark ? const Color(0xFFF8FAFC) : const Color(0xFF1E293B),
                    letterSpacing: -0.4,
                  ),
                  textAlign: TextAlign.center,
                ),

                const SizedBox(height: 3),

                FutureBuilder<String>(
                  future: UpdateCheckerService.currentAppVersion(),
                  builder: (context, snapshot) {
                    final ver = snapshot.data ?? WhatsNewDialog._currentVersionKey;
                    return Text(
                      'v$ver • Card ${_selectedStickerIndex + 1} of ${_activeFeatures.length} • Swipe right to explore',
                      style: GoogleFonts.ubuntu(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                      ),
                    );
                  },
                ),

                const SizedBox(height: 14),

                // ── 1-by-1 Horizontal Feature Card Tour (PageView) ──
                SizedBox(
                  height: 206,
                  child: PageView.builder(
                    controller: _cardPageController,
                    itemCount: _activeFeatures.length,
                    onPageChanged: (i) {
                      haptic.selectionClick();
                      setState(() => _selectedStickerIndex = i);
                    },
                    itemBuilder: (context, i) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: _buildSelectedFeatureCard(_activeFeatures[i], isDark),
                      );
                    },
                  ),
                ),

                const SizedBox(height: 12),

                // ── Dot Indicators ──
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(_activeFeatures.length, (i) {
                    final active = _selectedStickerIndex == i;
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: active ? 22 : 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: active
                            ? VelvetColors.coralPeach
                            : (isDark ? Colors.white24 : const Color(0xFFCBD5E1)),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    );
                  }),
                ),

                const SizedBox(height: 14),

                // ── Bottom Navigation Controls: < Back & Next > ──
                Row(
                  children: [
                    // Back button (disabled on first card)
                    Expanded(
                      flex: 1,
                      child: OutlinedButton(
                        onPressed: _selectedStickerIndex > 0
                            ? () {
                                haptic.lightTap();
                                _cardPageController.previousPage(
                                  duration: const Duration(milliseconds: 250),
                                  curve: Curves.easeInOut,
                                );
                              }
                            : null,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: isDark ? Colors.white70 : const Color(0xFF475569),
                          side: BorderSide(
                            color: isDark ? Colors.white24 : const Color(0xFFCBD5E1),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        child: Text(
                          '◀ Back',
                          style: GoogleFonts.ubuntu(
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    // Next / Explore button
                    Expanded(
                      flex: 2,
                      child: ElevatedButton(
                        onPressed: () {
                          haptic.lightTap();
                          if (_selectedStickerIndex < _activeFeatures.length - 1) {
                            _cardPageController.nextPage(
                              duration: const Duration(milliseconds: 250),
                              curve: Curves.easeInOut,
                            );
                          } else {
                            Navigator.of(context).pop();
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: VelvetColors.coralPeach,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          elevation: 2,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        child: Text(
                          _selectedStickerIndex < _activeFeatures.length - 1
                              ? 'Next Feature ▶'
                              : 'Explore Workspace',
                          style: GoogleFonts.ubuntu(
                            fontWeight: FontWeight.bold,
                            fontSize: 13.5,
                          ),
                        ),
                      ),
                    ),
                  ],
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

  /// Calculates position and staggered bobbing animation for each floating sticker (2 rows x 3 cols)
  Widget _buildFloatingSticker({
    required int index,
    required _FeatureItemData data,
    required bool isDark,
    required double progress,
    required HapticService haptic,
  }) {
    // Grid layout: 2x2 if <= 4 items, else 3 cols with 2 or 3 rows
    final total = _activeFeatures.length;
    final isFour = total <= 4;
    final isThreeRows = total > 6;
    final cols = isFour ? 2 : 3;
    final row = index ~/ cols;
    final col = index % cols;

    // Center offsets
    final double colSpacing = isFour ? 92.0 : 82.0;
    final double rowSpacing = isThreeRows ? 48.0 : 68.0;
    final double targetX = isFour ? (col - 0.5) * colSpacing : (col - 1.0) * colSpacing;
    final double targetY = isThreeRows ? (row - 1.0) * rowSpacing : (row - 0.5) * rowSpacing;

    // Staggered bobbing sine wave per icon
    final double phaseOffset = (col * 0.9 + row * 1.5);
    final double bobbing = math.sin((progress * 2 * math.pi) + phaseOffset) * 4.0;
    final double rotation = math.sin((progress * 2 * math.pi) + phaseOffset) * 0.04;

    final isSelected = _selectedStickerIndex == index;
    final double stickerSize = isThreeRows ? 44.0 : 52.0;
    final double iconSize = isThreeRows ? 18.0 : 24.0;

    return Transform.translate(
      offset: Offset(targetX, targetY + bobbing),
      child: Transform.rotate(
        angle: rotation,
        child: GestureDetector(
          onTap: () {
            // ── Polish 4: Mechanical Tick Tactile Haptic ─────────────────────
            haptic.mechanicalTick();
            setState(() => _selectedStickerIndex = index);
            // ── Polish 5: Spring-Physics Easing Curve ────────────────────────
            _cardPageController.animateToPage(
              index,
              duration: const Duration(milliseconds: 360),
              curve: Curves.easeOutBack,
            );
          },
          child: AnimatedScale(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutBack,
            scale: isSelected ? 1.15 : 1.0,
            child: Container(
              width: stickerSize,
              height: stickerSize,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [data.bgGradientStart, data.bgGradientEnd],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(isThreeRows ? 13 : 16),
                border: Border.all(
                  color: isSelected
                      ? VelvetColors.coralPeach
                      : (isDark ? Colors.white70 : Colors.white),
                  width: isSelected ? 3.0 : 2.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: data.bgGradientEnd.withValues(alpha: isSelected ? 0.45 : 0.25),
                    blurRadius: isSelected ? 14 : 8,
                    spreadRadius: isSelected ? 2 : 0,
                    offset: const Offset(0, 4),
                  ),
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.12),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Center(
                child: data.title.contains('Lottie Engine')
                    ? AppLottie.fiveStars(size: isThreeRows ? 26 : 32, repeat: true)
                    : (data.title.contains('Blinky')
                        ? AppLottie.hello(size: isThreeRows ? 24 : 30, repeat: true)
                        : ProfessionalIcon(
                            data.icon,
                            size: iconSize,
                            color: Colors.white,
                          )),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Inspector Card for the currently selected sticker
  Widget _buildSelectedFeatureCard(_FeatureItemData feature, bool isDark) {
    return Container(
      key: ValueKey(feature.title),
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E2532) : Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: feature.bgGradientStart.withValues(alpha: 0.45),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: feature.bgGradientStart.withValues(alpha: 0.10),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [feature.bgGradientStart, feature.bgGradientEnd],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.white, width: 1.5),
                ),
                child: Center(
                  child: feature.title.contains('Lottie Engine')
                      ? AppLottie.fiveStars(size: 26, repeat: true)
                      : (feature.title.contains('Blinky')
                          ? AppLottie.hello(size: 24, repeat: true)
                          : ProfessionalIcon(feature.icon, size: 17, color: Colors.white)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: feature.bgGradientStart.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        feature.shortTag.toUpperCase(),
                        style: GoogleFonts.ubuntu(
                          fontSize: 9.5,
                          fontWeight: FontWeight.bold,
                          color: feature.bgGradientStart,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      feature.title,
                      style: GoogleFonts.ubuntu(
                        fontSize: 13.5,
                        fontWeight: FontWeight.bold,
                        color: isDark ? const Color(0xFFF1F5F9) : const Color(0xFF1E293B),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          // Location Badge & Action Button Row
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: feature.bgGradientStart.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: feature.bgGradientStart.withValues(alpha: 0.25),
                      width: 0.8,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.near_me_rounded, size: 10.5, color: feature.bgGradientStart),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          feature.location,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.ubuntu(
                            fontSize: 9.5,
                            fontWeight: FontWeight.bold,
                            color: feature.bgGradientStart,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 6),
              _buildFeatureActionButton(context, feature),
            ],
          ),
          const SizedBox(height: 6),
          Expanded(
            child: Text(
              feature.desc,
              style: TextStyle(
                fontSize: 11.5,
                height: 1.35,
                color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF475569),
              ),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  /// Action button that navigates directly to the feature or triggers its preview
  Widget _buildFeatureActionButton(BuildContext context, _FeatureItemData feature) {
    final route = feature.route;
    if (route == null) return const SizedBox.shrink();

    String label = 'Open';
    if (route == '/settings?section=security' || route == '/settings?section=appearance') {
      label = 'Take Me There';
    } else if (route == '/search') {
      label = 'Search';
    } else if (route == '__spotlight__') {
      label = 'Spotlight';
    } else if (route == '__lpa__') {
      label = 'Calculate';
    } else if (route == '__resume__') {
      label = 'Match CV';
    } else if (route == '/blinky_chat') {
      label = 'Chat';
    } else if (route == '__diwali__') {
      label = 'Wishes';
    }

    return GestureDetector(
      onTap: () {
        HapticService().lightTap();
        if (route == '__spotlight__') {
          Navigator.of(context).pop();
          AppSpotlightModal.show(context);
        } else if (route == '__lpa__') {
          Navigator.of(context).pop();
          LpaTaxCalculatorModal.show(context);
        } else if (route == '__resume__') {
          Navigator.of(context).pop();
          PdfResumeMatcherModal.show(context);
        } else if (route == '__diwali__') {
          Navigator.of(context).pop();
          HappyDiwaliDialog.showManual(context);
        } else {
          Navigator.of(context).pop();
          context.push(route);
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: feature.bgGradientStart,
          borderRadius: BorderRadius.circular(8),
          boxShadow: [
            BoxShadow(
              color: feature.bgGradientStart.withValues(alpha: 0.35),
              blurRadius: 4,
              offset: const Offset(0, 1.5),
            ),
          ],
        ),
        child: Text(
          label,
          style: GoogleFonts.ubuntu(
            fontSize: 10,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}
