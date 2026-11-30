import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

// ─── Liquid Glass Task Completion Widget ──────────────────────────────────────
//
// A custom-painted sloshing liquid container.
// fillPercent: 0.0–1.0 (task completion ratio)
// No external physics lib — pure sin-wave oscillation.

class LiquidGlassContainer extends StatefulWidget {
  final double fillPercent;   // 0.0 – 1.0
  final Color liquidColor;
  final String label;
  final double height;
  final double borderRadius;

  const LiquidGlassContainer({
    super.key,
    required this.fillPercent,
    required this.liquidColor,
    required this.label,
    this.height = 70,
    this.borderRadius = 20,
  });

  @override
  State<LiquidGlassContainer> createState() => _LiquidGlassContainerState();
}

class _LiquidGlassContainerState extends State<LiquidGlassContainer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _waveCtrl;

  @override
  void initState() {
    super.initState();
    _waveCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat();
  }

  @override
  void dispose() {
    _waveCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pct = widget.fillPercent.clamp(0.0, 1.0);
    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.borderRadius),
      child: Container(
        height: widget.height,
        decoration: BoxDecoration(
          color: widget.liquidColor.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(widget.borderRadius),
          border: Border.all(
            color: widget.liquidColor.withValues(alpha: 0.25),
            width: 1.5,
          ),
        ),
        child: AnimatedBuilder(
          animation: _waveCtrl,
          builder: (ctx, _) {
            return Stack(
              children: [
                // Liquid fill
                CustomPaint(
                  size: Size.infinite,
                  painter: _LiquidWavePainter(
                    fillPercent: pct,
                    color: widget.liquidColor,
                    t: _waveCtrl.value,
                  ),
                ),

                // Label overlay
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          widget.label,
                          style: GoogleFonts.syne(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: pct > 0.5
                                ? Colors.white
                                : widget.liquidColor,
                          ),
                        ),
                      ),
                      Text(
                        '${(pct * 100).toInt()}%',
                        style: GoogleFonts.syne(
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                          color: pct > 0.5
                              ? Colors.white
                              : widget.liquidColor,
                        ),
                      ),
                    ],
                  ),
                ),

                // Glass shine
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: widget.height * 0.35,
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.white.withValues(alpha: 0.15),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

// ─── Wave Painter ─────────────────────────────────────────────────────────────

class _LiquidWavePainter extends CustomPainter {
  final double fillPercent;
  final Color color;
  final double t; // 0.0–1.0

  _LiquidWavePainter({
    required this.fillPercent,
    required this.color,
    required this.t,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (fillPercent <= 0) return;

    final fillY = size.height * (1 - fillPercent);
    final waveAmplitude = size.height * 0.06;
    final phase1 = t * math.pi * 2;
    final phase2 = t * math.pi * 2 + math.pi * 0.7;

    // Back wave (lighter)
    final backPaint = Paint()
      ..color = color.withValues(alpha: 0.25)
      ..style = PaintingStyle.fill;
    _drawWave(canvas, size, fillY, waveAmplitude, phase2, backPaint);

    // Front wave (solid)
    final frontPaint = Paint()
      ..color = color.withValues(alpha: 0.65)
      ..style = PaintingStyle.fill;
    _drawWave(canvas, size, fillY + waveAmplitude * 0.3, waveAmplitude, phase1, frontPaint);
  }

  void _drawWave(Canvas canvas, Size size, double fillY,
      double amp, double phase, Paint paint) {
    final path = Path();
    path.moveTo(0, size.height);
    path.lineTo(0, fillY);

    const steps = 60;
    for (var i = 0; i <= steps; i++) {
      final x = size.width * i / steps;
      final y = fillY + amp * math.sin(phase + (i / steps) * math.pi * 3);
      path.lineTo(x, y);
    }

    path.lineTo(size.width, size.height);
    path.close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_LiquidWavePainter old) =>
      old.t != t || old.fillPercent != fillPercent;
}

// ─── Domain color constants (for reuse) ──────────────────────────────────────

class LiquidColors {
  static const research = Color(0xFF60A5FA);
  static const jobs     = Color(0xFF34D399);
  static const projects = Color(0xFF8B5CF6);
  static const ideas    = Color(0xFFFFD700);

  LiquidColors._();
}

// ─── Project Completion Card ──────────────────────────────────────────────────

/// Drop-in widget for project detail / list cards.
/// Shows wave fill for completed tasks out of total.
class ProjectCompletionLiquid extends StatelessWidget {
  final int completedTasks;
  final int totalTasks;

  const ProjectCompletionLiquid({
    super.key,
    required this.completedTasks,
    required this.totalTasks,
  });

  @override
  Widget build(BuildContext context) {
    final pct = totalTasks == 0 ? 0.0 : completedTasks / totalTasks;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LiquidGlassContainer(
          fillPercent: pct,
          liquidColor: LiquidColors.projects,
          label: '$completedTasks / $totalTasks tasks complete',
          height: 56,
          borderRadius: 16,
        ),
      ],
    );
  }
}

