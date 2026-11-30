import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/theme/velvet_colors.dart';
import 'professional_icon.dart';

/// Single feature capability inside a spotlight step
class FeatureOptionItem {
  final String icon;
  final String label;
  final String description;
  final String? badge;
  final VoidCallback? onTry;

  const FeatureOptionItem({
    required this.icon,
    required this.label,
    required this.description,
    this.badge,
    this.onTry,
  });
}

/// A tour step definition: what to highlight, what to show, and what to try.
class SpotlightStep {
  final String id;
  final String title;
  final String subtitle;
  final String emoji;
  final String featureBadge;
  final int targetTabIndex; // 0: Vault, 1: Projects, 2: Research, 3: Jobs
  final GlobalKey? anchorKey;
  final List<FeatureOptionItem> options;
  final String? tryButtonLabel;
  final void Function(BuildContext context)? onTry;
  final String nextButtonLabel;
  final Color? themeColor;

  const SpotlightStep({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.emoji,
    required this.featureBadge,
    required this.targetTabIndex,
    this.anchorKey,
    required this.options,
    this.tryButtonLabel,
    this.onTry,
    this.nextButtonLabel = 'Next Feature →',
    this.themeColor,
  });

  Color resolvedColor(BuildContext context) {
    if (themeColor != null) return themeColor!;
    switch (targetTabIndex) {
      case 0:
        return const Color(0xFFFF6B6B); // Coral Sunset
      case 1:
        return const Color(0xFF10B981); // Matrix Mint
      case 2:
        return const Color(0xFF818CF8); // Cosmic Periwinkle
      case 3:
        return const Color(0xFF06B6D4); // Electric Cyan
      default:
        return VelvetColors.coralPeach;
    }
  }
}

/// Game-Style Interactive Feature Spotlight Overlay.
/// Highlights the exact feature control with a crystal-clear unblurred hole,
/// holographic target brackets, expanding radar ripples, and lets the user
/// TAP the hole directly or press "Try" to immediately experience the feature.
class FeatureSpotlightOverlay extends StatefulWidget {
  final List<SpotlightStep> steps;
  final ValueChanged<int>? onTabSwitch;
  final VoidCallback? onComplete;

  const FeatureSpotlightOverlay({
    super.key,
    required this.steps,
    this.onTabSwitch,
    this.onComplete,
  });

  static const String _kTourCompletedKey = 'pariyojana_feature_spotlight_v5_completed';

  /// Directly displays the game-style spotlight overlay for the given steps.
  static Future<void> showDirect(
    BuildContext context, {
    required List<SpotlightStep> steps,
    ValueChanged<int>? onTabSwitch,
    VoidCallback? onComplete,
  }) async {
    if (!context.mounted || steps.isEmpty) return;

    await showGeneralDialog(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.transparent,
      pageBuilder: (ctx, _, __) => FeatureSpotlightOverlay(
        steps: steps,
        onTabSwitch: onTabSwitch,
        onComplete: onComplete,
      ),
      transitionBuilder: (ctx, anim, _, child) => FadeTransition(
        opacity: anim,
        child: child,
      ),
      transitionDuration: const Duration(milliseconds: 250),
    );
  }

  /// Shows the tour if not already completed.
  static Future<void> showIfNeeded(
    BuildContext context, {
    required List<SpotlightStep> steps,
    ValueChanged<int>? onTabSwitch,
    VoidCallback? onComplete,
    bool force = false,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final isDone = prefs.getBool(_kTourCompletedKey) ?? false;
    if (isDone && !force) return;
    if (!context.mounted) return;

    await showDirect(
      context,
      steps: steps,
      onTabSwitch: onTabSwitch,
      onComplete: onComplete,
    );
  }

  @override
  State<FeatureSpotlightOverlay> createState() => _FeatureSpotlightOverlayState();
}

class _FeatureSpotlightOverlayState extends State<FeatureSpotlightOverlay>
    with TickerProviderStateMixin {
  int _step = 0;
  Rect? _targetRect;
  Rect? _currentAnimatedRect;

  late final AnimationController _pulse;
  late final Animation<double> _pulseAnim;

  late final AnimationController _sonar;
  late final Animation<double> _sonarAnim;

  late final AnimationController _bounce;
  late final Animation<double> _bounceAnim;

  AnimationController? _moveController;
  Animation<Rect?>? _rectAnimation;

  @override
  void initState() {
    super.initState();
    // 1. Holographic pulse animation
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 950),
    )..repeat(reverse: true);
    _pulseAnim = Tween<double>(begin: 1.0, end: 1.07).animate(
      CurvedAnimation(parent: _pulse, curve: Curves.easeInOut),
    );

    // 2. Continuous radar sonar expanding ripple
    _sonar = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();
    _sonarAnim = Tween<double>(begin: 1.0, end: 1.35).animate(
      CurvedAnimation(parent: _sonar, curve: Curves.easeOutQuad),
    );

    // 3. Pointer bounce
    _bounce = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    )..repeat(reverse: true);
    _bounceAnim = Tween<double>(begin: -4.0, end: 4.0).animate(
      CurvedAnimation(parent: _bounce, curve: Curves.easeInOut),
    );

    _syncTabAndHole();
  }

  @override
  void dispose() {
    _pulse.dispose();
    _sonar.dispose();
    _bounce.dispose();
    _moveController?.dispose();
    super.dispose();
  }

  SpotlightStep get _current => widget.steps[_step];
  bool get _isLast => _step == widget.steps.length - 1;

  void _syncTabAndHole() {
    widget.onTabSwitch?.call(_current.targetTabIndex);
    _updateHole();
  }

  void _updateHole() {
    final key = _current.anchorKey;
    if (key == null) {
      if (mounted) {
        setState(() {
          _targetRect = null;
          _currentAnimatedRect = null;
        });
      }
      return;
    }

    void measure() {
      if (!mounted) return;
      final box = key.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.attached) return;
      final pos = box.localToGlobal(Offset.zero);
      final newRect = Rect.fromLTWH(
        pos.dx - 10,
        pos.dy - 8,
        box.size.width + 20,
        box.size.height + 16,
      );

      if (_currentAnimatedRect == null) {
        setState(() {
          _targetRect = newRect;
          _currentAnimatedRect = newRect;
        });
      } else if (_targetRect != newRect) {
        _targetRect = newRect;
        _moveController?.dispose();
        _moveController = AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 320),
        );
        _rectAnimation = RectTween(
          begin: _currentAnimatedRect,
          end: newRect,
        ).animate(
          CurvedAnimation(parent: _moveController!, curve: Curves.easeInOutCubic),
        )..addListener(() {
            if (mounted) {
              setState(() {
                _currentAnimatedRect = _rectAnimation?.value;
              });
            }
          });
        _moveController!.forward();
      }
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      measure();
      Future.delayed(const Duration(milliseconds: 100), measure);
      Future.delayed(const Duration(milliseconds: 240), measure);
    });
  }

  Future<void> _handleHoleOrTryTap() async {
    await HapticFeedback.heavyImpact();
    final tryCb = _current.onTry;

    if (mounted) Navigator.of(context).pop();
    widget.onComplete?.call();

    if (tryCb != null && mounted) {
      tryCb(context);
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.auto_awesome_rounded, size: 18, color: Colors.white),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Quest Active: ${_current.title}! Try it now.',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          backgroundColor: _current.resolvedColor(context),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }

  Future<void> _advance() async {
    await HapticFeedback.lightImpact();

    if (_isLast) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(FeatureSpotlightOverlay._kTourCompletedKey, true);
      if (mounted) Navigator.of(context).pop();
      widget.onComplete?.call();
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            content: const Row(
              children: [
                Icon(Icons.verified_rounded, size: 18, color: Colors.white),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Quest Complete! +150 Master XP Unlocked • Sovereign Workspace Ready',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            backgroundColor: _current.resolvedColor(context),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            duration: const Duration(seconds: 3),
          ),
        );
      }
      return;
    }

    setState(() {
      _step++;
    });
    _syncTabAndHole();
  }

  void _back() {
    if (_step > 0) {
      HapticFeedback.lightImpact();
      setState(() {
        _step--;
      });
      _syncTabAndHole();
    }
  }

  void _jumpTo(int index) {
    if (index >= 0 && index < widget.steps.length) {
      HapticFeedback.selectionClick();
      setState(() {
        _step = index;
      });
      _syncTabAndHole();
    }
  }

  Future<void> _skip() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(FeatureSpotlightOverlay._kTourCompletedKey, true);
    if (mounted) Navigator.of(context).pop();
    widget.onComplete?.call();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final topPadding = MediaQuery.of(context).padding.top;
    final bottomPadding = MediaQuery.of(context).padding.bottom;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeColor = _current.resolvedColor(context);

    final hole = _currentAnimatedRect;
    final isHoleInBottomHalf =
        hole != null && hole.center.dy > (size.height / 2);

    return Material(
      color: Colors.transparent,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // ── 1. True Transparent Cutout Hole over Blurred Dim Backdrop ────────
          ClipPath(
            clipper: _HoleClipper(
              holeRect: hole,
              radius: 18.0,
            ),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
              child: Container(
                color: Colors.black.withAlpha(210),
              ),
            ),
          ),

          // ── 2. Expanding Sonar Radar Wave around Hole ───────────────────────
          if (hole != null)
            Positioned.fromRect(
              rect: hole,
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: _sonarAnim,
                  builder: (_, __) {
                    final scale = _sonarAnim.value;
                    final alpha = ((1.35 - scale) / 0.35 * 130).clamp(0, 130).toInt();
                    return Transform.scale(
                      scale: scale,
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(
                            color: activeColor.withAlpha(alpha),
                            width: 1.5,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),

          // ── 3. Interactive Pulsing Neon Reticle Ring (TAP TO ACTIVATE!) ───────
          if (hole != null)
            Positioned.fromRect(
              rect: hole,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  if (_current.onTry != null) {
                    _handleHoleOrTryTap();
                  } else {
                    _advance();
                  }
                },
                child: AnimatedBuilder(
                  animation: _pulseAnim,
                  builder: (_, __) => Transform.scale(
                    scale: _pulseAnim.value,
                    child: CustomPaint(
                      painter: _ReticleCornerPainter(
                        color: activeColor,
                        glowAlpha: 180,
                      ),
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: activeColor,
                            width: 2.5,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: activeColor.withAlpha(160),
                              blurRadius: 18,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),

          // ── 4. High-Tech Bouncing Pointer HUD Tag ────────────────────────────
          if (hole != null)
            Positioned(
              left: math.max(16.0, math.min(size.width - 250, hole.center.dx - 105)),
              top: isHoleInBottomHalf
                  ? math.max(topPadding + 10, hole.top - 46)
                  : math.min(size.height - bottomPadding - 60, hole.bottom + 10),
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: _bounceAnim,
                  builder: (_, child) => Transform.translate(
                    offset: Offset(0, isHoleInBottomHalf ? _bounceAnim.value : -_bounceAnim.value),
                    child: child,
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          activeColor,
                          activeColor.withAlpha(200),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withAlpha(100),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                        BoxShadow(
                          color: activeColor.withAlpha(180),
                          blurRadius: 16,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isHoleInBottomHalf
                              ? Icons.arrow_downward_rounded
                              : Icons.arrow_upward_rounded,
                          size: 13,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          _current.onTry != null ? 'TAP TARGET TO ENGAGE' : _current.featureBadge,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

          // ── 5. Main Game Mission Briefing Card ──────────────────────────────
          Positioned(
            left: 16,
            right: 16,
            top: isHoleInBottomHalf ? (topPadding + 20) : null,
            bottom: (!isHoleInBottomHalf)
                ? (bottomPadding + 40)
                : null,
            child: _PillarCard(
              step: _current,
              stepIndex: _step,
              totalSteps: widget.steps.length,
              isLast: _isLast,
              themeColor: activeColor,
              onNext: _advance,
              onBack: _back,
              onJump: _jumpTo,
              onSkip: _skip,
              onTry: _handleHoleOrTryTap,
              isDark: isDark,
            ),
          ),
        ],
      ),
    );
  }
}

/// Cuts out a transparent hole in a path so BackdropFilter leaves the hole unblurred.
class _HoleClipper extends CustomClipper<Path> {
  final Rect? holeRect;
  final double radius;

  _HoleClipper({this.holeRect, this.radius = 18.0});

  @override
  Path getClip(Size size) {
    final full = Path()..addRect(Rect.fromLTWH(0, 0, size.width, size.height));
    if (holeRect == null) return full;

    final hole = Path()
      ..addRRect(RRect.fromRectAndRadius(holeRect!, Radius.circular(radius)));
    return Path.combine(PathOperation.difference, full, hole);
  }

  @override
  bool shouldReclip(_HoleClipper oldClipper) => oldClipper.holeRect != holeRect;
}

/// Draws sci-fi game HUD corner reticle brackets ⌜ ⌝ ⌞ ⌟ around target
class _ReticleCornerPainter extends CustomPainter {
  final Color color;
  final int glowAlpha;

  _ReticleCornerPainter({
    required this.color,
    required this.glowAlpha,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 3.2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    const cornerLen = 14.0;
    const offset = 4.0;

    // Top-Left
    canvas.drawLine(const Offset(-offset, -offset), const Offset(cornerLen - offset, -offset), paint);
    canvas.drawLine(const Offset(-offset, -offset), const Offset(-offset, cornerLen - offset), paint);

    // Top-Right
    canvas.drawLine(Offset(size.width + offset, -offset), Offset(size.width - cornerLen + offset, -offset), paint);
    canvas.drawLine(Offset(size.width + offset, -offset), Offset(size.width + offset, cornerLen - offset), paint);

    // Bottom-Left
    canvas.drawLine(Offset(-offset, size.height + offset), Offset(cornerLen - offset, size.height + offset), paint);
    canvas.drawLine(Offset(-offset, size.height + offset), Offset(-offset, size.height - cornerLen + offset), paint);

    // Bottom-Right
    canvas.drawLine(Offset(size.width + offset, size.height + offset), Offset(size.width - cornerLen + offset, size.height + offset), paint);
    canvas.drawLine(Offset(size.width + offset, size.height + offset), Offset(size.width + offset, size.height - cornerLen + offset), paint);
  }

  @override
  bool shouldRepaint(_ReticleCornerPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.glowAlpha != glowAlpha;
}

class _PillarCard extends StatelessWidget {
  final SpotlightStep step;
  final int stepIndex;
  final int totalSteps;
  final bool isLast;
  final Color themeColor;
  final VoidCallback onNext;
  final VoidCallback onBack;
  final ValueChanged<int> onJump;
  final VoidCallback onSkip;
  final VoidCallback onTry;
  final bool isDark;

  const _PillarCard({
    required this.step,
    required this.stepIndex,
    required this.totalSteps,
    required this.isLast,
    required this.themeColor,
    required this.onNext,
    required this.onBack,
    required this.onJump,
    required this.onSkip,
    required this.onTry,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      builder: (_, v, child) => Transform.translate(
        offset: Offset(0, 16 * (1 - v)),
        child: Opacity(opacity: v, child: child),
      ),
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.72,
        ),
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF0F172A) : Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: isDark ? Colors.white12 : const Color(0xFFE2E8F0),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.08),
              blurRadius: 28,
              offset: const Offset(0, 10),
            ),
            BoxShadow(
              color: const Color(0xFF8B5CF6).withValues(alpha: isDark ? 0.15 : 0.08),
              blurRadius: 18,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── 1. Top Row: STEP X OF Y pill + Dot + Category pill + Close X button ──
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF312E81).withValues(alpha: 0.5) : const Color(0xFFEEF2FF),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    'STEP ${stepIndex + 1} OF $totalSteps',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                      color: isDark ? const Color(0xFFA5B4FC) : const Color(0xFF6366F1),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  width: 5,
                  height: 5,
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFFA5B4FC) : const Color(0xFF6366F1),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3.5),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF0A0A0C) : const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isDark ? Colors.white12 : const Color(0xFFE2E8F0),
                      ),
                    ),
                    child: Text(
                      step.featureBadge,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: isDark ? const Color(0xFFCBD5E1) : const Color(0xFF334155),
                      ),
                    ),
                  ),
                ),
                const Spacer(),
                GestureDetector(
                  onTap: onSkip,
                  behavior: HitTestBehavior.opaque,
                  child: Container(
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.04),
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
            const SizedBox(height: 14),

            // ── 2. Feature Identity Header: Icon squircle + Title + Meta ─────────
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF312E81).withValues(alpha: 0.35) : const Color(0xFFEEF2FF),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  alignment: Alignment.center,
                  child: ProfessionalIcon(
                    step.emoji,
                    size: 24,
                    color: step.resolvedColor(context),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        step.title,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                          color: isDark ? Colors.white : const Color(0xFF0F172A),
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        step.subtitle,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // ── 3. Body Descriptive Paragraph ──────────────────────────────────
            Flexible(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Text(
                  step.options.isNotEmpty
                      ? step.options.map((o) => '${o.label}: ${o.description}').join('\n\n')
                      : step.subtitle,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12.5,
                    height: 1.48,
                    color: isDark ? const Color(0xFFCBD5E1) : const Color(0xFF475569),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // ── 4. Jump To Feature Row (1, 2, 3, 4, 5) ──────────────────────────
            Row(
              children: [
                Text(
                  'JUMP TO FEATURE:',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.1,
                    color: isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8),
                  ),
                ),
                const Spacer(),
                Row(
                  children: List.generate(totalSteps, (i) {
                    final isCurrent = i == stepIndex;
                    return GestureDetector(
                      onTap: () => onJump(i),
                      behavior: HitTestBehavior.opaque,
                      child: Container(
                        margin: const EdgeInsets.only(left: 6),
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          color: isCurrent
                              ? (isDark ? Colors.white : const Color(0xFF0F172A))
                              : (isDark ? const Color(0xFF0A0A0C) : const Color(0xFFF1F5F9)),
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          '${i + 1}',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: isCurrent
                                ? (isDark ? const Color(0xFF0F172A) : Colors.white)
                                : (isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B)),
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // ── 5. Action Buttons Bar: Skip Tour + Back + Next / Finish ───────────
            Row(
              children: [
                TextButton(
                  onPressed: onSkip,
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                  ),
                  child: Text(
                    'Skip Tour',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                    ),
                  ),
                ),
                const Spacer(),
                if (stepIndex > 0) ...[
                  OutlinedButton.icon(
                    onPressed: onBack,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: isDark ? Colors.white : const Color(0xFF0F172A),
                      side: BorderSide(
                        color: isDark ? Colors.white24 : const Color(0xFFCBD5E1),
                      ),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                    ),
                    icon: const Icon(Icons.chevron_left_rounded, size: 16),
                    label: Text(
                      'Back',
                      style: GoogleFonts.plusJakartaSans(fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                ElevatedButton(
                  onPressed: onNext,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0F172A),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                    elevation: 1,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        isLast ? 'Finish' : 'Next',
                        style: GoogleFonts.plusJakartaSans(fontSize: 12.5, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        isLast ? Icons.check_rounded : Icons.chevron_right_rounded,
                        size: 16,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
