import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/velvet_colors.dart';
import '../../core/theme/app_logo_provider.dart';
import 'pariyojana_logo.dart';

/// Studio-grade luxury launch animation for Pariyojana.
/// Renders the signature vector animated 'P' for default style,
/// or the active user-selected custom logo (e.g. Cosmic Orb, Twilight Cat)
/// enveloped in glowing particle aura and fluid breathing motion.
class StudioPAnimation extends ConsumerStatefulWidget {
  final double size;
  final bool useClassicFallback;
  final VoidCallback? onAnimationComplete;

  const StudioPAnimation({
    super.key,
    this.size = 140,
    this.useClassicFallback = true,
    this.onAnimationComplete,
  });

  @override
  ConsumerState<StudioPAnimation> createState() => _StudioPAnimationState();
}

class _StudioPAnimationState extends ConsumerState<StudioPAnimation>
    with TickerProviderStateMixin {
  late AnimationController _drawController;
  late AnimationController _glowController;
  late Animation<double> _strokeProgress;
  late Animation<double> _glowPulse;
  late Animation<double> _scalePulse;

  @override
  void initState() {
    super.initState();

    // 1. Vector Stroke Drawing Controller (1200ms)
    _drawController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );

    _strokeProgress = CurvedAnimation(
      parent: _drawController,
      curve: Curves.easeInOutCubic,
    );

    // 2. Continuous Ambient Glow / Pulse (2200ms loop)
    _glowController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat(reverse: true);

    _glowPulse = Tween<double>(begin: 0.6, end: 1.0).animate(
      CurvedAnimation(parent: _glowController, curve: Curves.easeInOut),
    );

    _scalePulse = Tween<double>(begin: 0.98, end: 1.02).animate(
      CurvedAnimation(parent: _glowController, curve: Curves.easeInOut),
    );

    _drawController.forward().then((_) {
      widget.onAnimationComplete?.call();
    });
  }

  @override
  void dispose() {
    _drawController.dispose();
    _glowController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final style = ref.watch(appLogoProvider);

    if (widget.useClassicFallback || style != AppLogoStyle.pariyojanaDefault) {
      return AnimatedBuilder(
        animation: _glowController,
        builder: (context, _) {
          return Transform.scale(
            scale: _scalePulse.value,
            child: SizedBox(
              width: widget.size,
              height: widget.size,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: widget.size * 0.9,
                    height: widget.size * 0.9,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFFE23E02)
                              .withValues(alpha: 0.35 * _glowPulse.value),
                          blurRadius: widget.size * 0.45,
                          spreadRadius: widget.size * 0.05,
                        ),
                      ],
                    ),
                  ),
                  PariyojanaLogo(size: widget.size),
                ],
              ),
            ),
          );
        },
      );
    }

    return AnimatedBuilder(
      animation: Listenable.merge([_drawController, _glowController]),
      builder: (context, child) {
        return Transform.scale(
          scale: _scalePulse.value,
          child: SizedBox(
            width: widget.size,
            height: widget.size,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // 1. Ambient Background Soft Glow
                Container(
                  width: widget.size * 0.9,
                  height: widget.size * 0.9,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: VelvetColors.coralPeach
                            .withValues(alpha: 0.28 * _glowPulse.value),
                        blurRadius: widget.size * 0.45,
                        spreadRadius: widget.size * 0.05,
                      ),
                      BoxShadow(
                        color: const Color(0xFF6366F1)
                            .withValues(alpha: 0.18 * _glowPulse.value),
                        blurRadius: widget.size * 0.55,
                        spreadRadius: widget.size * 0.02,
                      ),
                    ],
                  ),
                ),

                // 2. Rounded Glass Enclosure
                Container(
                  width: widget.size,
                  height: widget.size,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(widget.size * 0.28),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Colors.white.withValues(alpha: 0.12),
                        Colors.white.withValues(alpha: 0.03),
                      ],
                    ),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.22),
                      width: 1.5,
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(widget.size * 0.28),
                    child: CustomPaint(
                      size: Size(widget.size, widget.size),
                      painter: _StudioPPainter(
                        progress: _strokeProgress.value,
                        glowAlpha: _glowPulse.value,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Custom painter that mathematically draws the luxury "P" curve and stem
class _StudioPPainter extends CustomPainter {
  final double progress;
  final double glowAlpha;

  _StudioPPainter({
    required this.progress,
    required this.glowAlpha,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // The Letter "P" Path Definition
    final path = Path();

    // Stem: Top to Bottom
    final stemTop = Offset(w * 0.32, h * 0.20);
    final stemBottom = Offset(w * 0.32, h * 0.82);

    // Upper Bowl: Begins at stemTop, curves right to apex, curves back to middle of stem
    final bowlMid = Offset(w * 0.32, h * 0.54);
    final control1 = Offset(w * 0.82, h * 0.20);
    final control2 = Offset(w * 0.82, h * 0.54);

    path.moveTo(stemBottom.dx, stemBottom.dy);
    path.lineTo(stemTop.dx, stemTop.dy);
    path.cubicTo(
      control1.dx,
      control1.dy,
      control2.dx,
      control2.dy,
      bowlMid.dx,
      bowlMid.dy,
    );

    // Measure total path length to draw proportionally
    final pathMetrics = path.computeMetrics().toList();
    if (pathMetrics.isEmpty) return;

    final metric = pathMetrics.first;
    final extractLength = metric.length * progress;
    final drawPath = metric.extractPath(0.0, extractLength);

    // 1. Shimmering Studio Glow Paint (Wide, soft, warm luxury aura)
    final glowPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.15
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..shader = const LinearGradient(
        colors: [
          Color(0xFFFF6B4A), // Velvet Coral
          Color(0xFFF59E0B), // Warm Amber Gold
          Color(0xFFFF8E53), // Radiant Rose Peach
        ],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ).createShader(Rect.fromLTWH(0, 0, w, h))
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, w * 0.07 * glowAlpha);

    canvas.drawPath(drawPath, glowPaint);

    // 2. High-Definition Core Precision Stroke (Sharp, luminous, studio-grade)
    final corePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.095
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..shader = const LinearGradient(
        colors: [
          Color(0xFFFFFFFF), // Crisp Diamond White
          Color(0xFFFF8A65), // Warm Peach
          Color(0xFFFF5722), // Signature Deep Coral
        ],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ).createShader(Rect.fromLTWH(0, 0, w, h));

    canvas.drawPath(drawPath, corePaint);

    // 3. Leading Head Sparkle (Glowing dot at the head of the stroke)
    if (progress > 0.02 && progress < 0.99) {
      final tangent = metric.getTangentForOffset(extractLength);
      if (tangent != null) {
        final sparkPos = tangent.position;
        final sparkPaint = Paint()
          ..color = Colors.white
          ..style = PaintingStyle.fill
          ..maskFilter = MaskFilter.blur(BlurStyle.solid, w * 0.03);

        canvas.drawCircle(sparkPos, w * 0.05, sparkPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _StudioPPainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.glowAlpha != glowAlpha;
  }
}
