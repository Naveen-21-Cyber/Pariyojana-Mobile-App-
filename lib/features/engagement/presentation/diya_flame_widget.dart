// lib/features/engagement/presentation/diya_flame_widget.dart
// PARIYOJANA — Sacred Terracotta Diya Flame System
// Vibrant Indian Saffron, Incandescent Gold & Handcrafted Terracotta Oil Lamp
// ZERO white paint, ZERO dull grey. Deep radiant warmth and floating embers.

import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

// ─── Diya Tier ────────────────────────────────────────────────────────────────

enum DiyaTier {
  unlit,       // 0 days — Kindling Ember (warm sacred glow, inviting consistency)
  spark,       // 1–6 days — Radiant Flame
  flicker,     // 7–13 days — Blazing Saffron
  burning,     // 14–29 days — Golden Inferno
  blazing,     // 30–99 days — Cosmic Violet-Gold
  inferno,     // 100–364 days — Electric Blue Lotus
  eternal,     // 365+ days — Divine Sun Surya
}

DiyaTier diyaTierForDays(int days) {
  if (days <= 0)   return DiyaTier.unlit;
  if (days < 7)    return DiyaTier.spark;
  if (days < 14)   return DiyaTier.flicker;
  if (days < 30)   return DiyaTier.burning;
  if (days < 100)  return DiyaTier.blazing;
  if (days < 365)  return DiyaTier.inferno;
  return DiyaTier.eternal;
}

Color _flameBase(DiyaTier tier) {
  switch (tier) {
    case DiyaTier.unlit:   return const Color(0xFFE65100); // Deep sacred vermilion
    case DiyaTier.spark:   return const Color(0xFFFF3D00); // Saffron fire
    case DiyaTier.flicker: return const Color(0xFFFF6D00); // Blazing amber
    case DiyaTier.burning: return const Color(0xFFFF3D00); // Molten crimson
    case DiyaTier.blazing: return const Color(0xFFD500F9); // Royal violet flame
    case DiyaTier.inferno: return const Color(0xFF00B0FF); // Electric blue lotus
    case DiyaTier.eternal: return const Color(0xFFFFAB00); // Divine gold
  }
}

Color _flameMid(DiyaTier tier) {
  switch (tier) {
    case DiyaTier.unlit:   return const Color(0xFFFF8F00); // Warm marigold
    case DiyaTier.spark:   return const Color(0xFFFFB300); // Golden flame
    case DiyaTier.flicker: return const Color(0xFFFFD54F); // Bright amber
    case DiyaTier.burning: return const Color(0xFFFF8A00); // Incandescent orange
    case DiyaTier.blazing: return const Color(0xFFFF4081); // Radiant magenta
    case DiyaTier.inferno: return const Color(0xFF00E5FF); // Cyan core
    case DiyaTier.eternal: return const Color(0xFFFFD700); // Sunburst
  }
}

Color _flameTip(DiyaTier tier) {
  switch (tier) {
    case DiyaTier.unlit:   return const Color(0xFFFFF176); // Warm golden tip
    case DiyaTier.spark:   return const Color(0xFFFFF9C4); // Luminous yellow
    case DiyaTier.flicker: return const Color(0xFFFFFDE7); // Incandescent white-gold
    case DiyaTier.burning: return const Color(0xFFFFE082); // Molten yellow
    case DiyaTier.blazing: return const Color(0xFFF8BBD0); // Soft violet-pink
    case DiyaTier.inferno: return const Color(0xFFE1F5FE); // Pale cyan
    case DiyaTier.eternal: return const Color(0xFFFFFFFF); // Pure Surya white
  }
}

Color _glowColor(DiyaTier tier) {
  switch (tier) {
    case DiyaTier.unlit:   return const Color(0xFFFF6D00).withValues(alpha: 0.55); // Rich warm ambient glow
    case DiyaTier.spark:   return const Color(0xFFFF5722).withValues(alpha: 0.70);
    case DiyaTier.flicker: return const Color(0xFFFF9800).withValues(alpha: 0.75);
    case DiyaTier.burning: return const Color(0xFFFF3D00).withValues(alpha: 0.80);
    case DiyaTier.blazing: return const Color(0xFFD500F9).withValues(alpha: 0.80);
    case DiyaTier.inferno: return const Color(0xFF00B0FF).withValues(alpha: 0.85);
    case DiyaTier.eternal: return const Color(0xFFFFD700).withValues(alpha: 0.90);
  }
}

String _tierLabel(DiyaTier tier) {
  switch (tier) {
    case DiyaTier.unlit:   return 'Sacred Diya';
    case DiyaTier.spark:   return 'Rising Spark';
    case DiyaTier.flicker: return 'Golden Flicker';
    case DiyaTier.burning: return 'Blazing Flame';
    case DiyaTier.blazing: return 'Cosmic Fire';
    case DiyaTier.inferno: return 'Blue Lotus Inferno';
    case DiyaTier.eternal: return 'Eternal Surya';
  }
}

// ─── Cinematic Diya Flame Widget ──────────────────────────────────────────────

class DiyaFlameWidget extends StatefulWidget {
  final int days;
  final int freezeCount;
  final double size;
  final bool showLabel;
  final bool completedToday;

  const DiyaFlameWidget({
    super.key,
    required this.days,
    this.freezeCount = 0,
    this.size = 80,
    this.showLabel = false,
    this.completedToday = true,
  });

  @override
  State<DiyaFlameWidget> createState() => _DiyaFlameWidgetState();
}

class _DiyaFlameWidgetState extends State<DiyaFlameWidget>
    with TickerProviderStateMixin {
  late final AnimationController _flameCtrl;
  late final AnimationController _glowCtrl;
  late final AnimationController _sparkCtrl;
  late final AnimationController _innerCtrl;
  late final Animation<double> _flameSway;
  late final Animation<double> _glowPulse;
  late final Animation<double> _innerFlicker;

  @override
  void initState() {
    super.initState();
    _flameCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 950),
    )..repeat(reverse: true);

    _glowCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);

    _sparkCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();

    _innerCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 550),
    )..repeat(reverse: true);

    _flameSway = Tween(begin: -0.09, end: 0.09).animate(
      CurvedAnimation(parent: _flameCtrl, curve: Curves.easeInOutSine),
    );
    _glowPulse = Tween(begin: 0.70, end: 1.0).animate(
      CurvedAnimation(parent: _glowCtrl, curve: Curves.easeInOut),
    );
    _innerFlicker = Tween(begin: 0.82, end: 1.0).animate(
      CurvedAnimation(parent: _innerCtrl, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _flameCtrl.dispose();
    _glowCtrl.dispose();
    _sparkCtrl.dispose();
    _innerCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tier = diyaTierForDays(widget.days);
    final base = widget.completedToday ? _flameBase(tier) : const Color(0xFF00C853);
    final mid  = widget.completedToday ? _flameMid(tier)  : const Color(0xFF00E676);
    final tip  = widget.completedToday ? _flameTip(tier)  : const Color(0xFFB9F6CA);
    final glow = widget.completedToday ? _glowColor(tier) : const Color(0xFF00E676).withValues(alpha: 0.65);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        RepaintBoundary(
          child: SizedBox(
            width: widget.size * 1.5,
            height: widget.size * 1.5,
            child: AnimatedBuilder(
              animation: Listenable.merge([_flameCtrl, _glowCtrl, _sparkCtrl, _innerCtrl]),
              builder: (ctx, _) {
              return Stack(
                alignment: Alignment.center,
                clipBehavior: Clip.none,
                children: [
                  // ── Broad Radiant Aura (Multi-layer Breathing Halo) ───
                  Container(
                    width: widget.size * 1.6,
                    height: widget.size * 0.9,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: glow.withValues(alpha: _glowPulse.value * 0.55),
                          blurRadius: widget.size * 0.85,
                          spreadRadius: widget.size * 0.12,
                        ),
                        BoxShadow(
                          color: mid.withValues(alpha: _glowPulse.value * 0.35),
                          blurRadius: widget.size * 0.45,
                          spreadRadius: widget.size * 0.04,
                        ),
                      ],
                    ),
                  ),

                  // ── Ambient Radial Glow Gradient ───
                  Container(
                    width: widget.size * 1.35,
                    height: widget.size * 1.35,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          glow.withValues(alpha: _glowPulse.value * 0.38),
                          base.withValues(alpha: 0.14),
                          Colors.transparent,
                        ],
                        stops: const [0.0, 0.55, 1.0],
                      ),
                    ),
                  ),

                  // ── Rising Golden Embers (Always active for warmth) ───
                  ..._buildEmbers(tier, base),

                  // ── Outer Flame Petal (Luminous Saffron/Vermilion) ───
                  Positioned(
                    bottom: widget.size * 0.18,
                    child: Transform.rotate(
                      angle: _flameSway.value * 1.3,
                      alignment: Alignment.bottomCenter,
                      child: CustomPaint(
                        size: Size(widget.size * 0.65, widget.size * 0.95),
                        painter: _FlamePetalPainter(
                          baseColor: base.withValues(alpha: 0.88),
                          tipColor: mid.withValues(alpha: 0.30),
                          sway: _flameSway.value,
                          widthScale: 1.0,
                        ),
                      ),
                    ),
                  ),

                  // ── Mid Flame Petal (Golden Marigold Core) ───
                  Positioned(
                    bottom: widget.size * 0.20,
                    child: Transform.rotate(
                      angle: _flameSway.value * 0.8,
                      alignment: Alignment.bottomCenter,
                      child: CustomPaint(
                        size: Size(widget.size * 0.46, widget.size * 0.80),
                        painter: _FlamePetalPainter(
                          baseColor: mid,
                          tipColor: tip.withValues(alpha: 0.60),
                          sway: _flameSway.value * 0.6,
                          widthScale: 0.85,
                        ),
                      ),
                    ),
                  ),

                  // ── Inner Bright Incandescent Core ───
                  Positioned(
                    bottom: widget.size * 0.22,
                    child: Transform.rotate(
                      angle: _flameSway.value * 0.3,
                      alignment: Alignment.bottomCenter,
                      child: Opacity(
                        opacity: _innerFlicker.value,
                        child: CustomPaint(
                          size: Size(widget.size * 0.26, widget.size * 0.52),
                          painter: _FlamePetalPainter(
                            baseColor: const Color(0xFFFFF9C4),
                            tipColor: tip,
                            sway: _flameSway.value * 0.2,
                            widthScale: 0.65,
                          ),
                        ),
                      ),
                    ),
                  ),

                  // ── Terracotta Earthen Diya Pot Base ───
                  Positioned(
                    bottom: 0,
                    child: CustomPaint(
                      size: Size(widget.size * 0.95, widget.size * 0.38),
                      painter: _DiyaBasePainter(tier: tier),
                    ),
                  ),

                  // ── Glowing Wick Dot ───
                  Positioned(
                    bottom: widget.size * 0.28,
                    child: Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: Color(0xFFFFF9C4),
                        boxShadow: [
                          BoxShadow(
                            color: Color(0xFFFFD54F),
                            blurRadius: 8,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                    ),
                  ),

                  // ── Eternal Shimmer for 365+ Days ───
                  if (tier == DiyaTier.eternal)
                    Positioned(
                      bottom: widget.size * 0.18,
                      child: _EternalShimmer(size: widget.size, t: _sparkCtrl.value),
                    ),
                ],
              );
            },
            ),
          ),
        ),

        if (widget.showLabel) ...[
          const SizedBox(height: 6),
          Text(
            _tierLabel(tier),
            style: GoogleFonts.syne(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: base,
              letterSpacing: 0.5,
            ),
          ),
        ],

        // Freeze shields row (shown with label)
        if (widget.showLabel && widget.freezeCount > 0) ...[
          const SizedBox(height: 4),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: List.generate(
              widget.freezeCount.clamp(0, 5),
              (i) => const Padding(
                padding: EdgeInsets.symmetric(horizontal: 2),
                child: Icon(
                  Icons.shield_rounded,
                  size: 14,
                  color: Color(0xFF64B5F6),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  List<Widget> _buildEmbers(DiyaTier tier, Color base) {
    const emberCount = 8;
    return List.generate(emberCount, (i) {
      final t = (_sparkCtrl.value + i / emberCount) % 1.0;
      final angle = (i * 0.8) + _flameSway.value * 2;
      final dist = (t * widget.size * 0.65) + 6.0;
      final x = math.sin(angle) * (widget.size * 0.22);
      final y = -dist - (widget.size * 0.12);
      final opacity = (math.sin(t * math.pi)).clamp(0.0, 1.0);
      final emberSize = 2.5 + (i % 3) * 1.5;

      return Transform.translate(
        offset: Offset(x, y),
        child: Opacity(
          opacity: opacity,
          child: Container(
            width: emberSize,
            height: emberSize * 1.3,
            decoration: BoxDecoration(
              color: (i % 2 == 0) ? const Color(0xFFFFD54F) : base,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFFF8F00).withValues(alpha: 0.6),
                  blurRadius: 4,
                  spreadRadius: 1,
                ),
              ],
            ),
          ),
        ),
      );
    });
  }
}

// ─── Flame Petal Painter ──────────────────────────────────────────────────────

class _FlamePetalPainter extends CustomPainter {
  final Color baseColor;
  final Color tipColor;
  final double sway;
  final double widthScale;

  _FlamePetalPainter({
    required this.baseColor,
    required this.tipColor,
    required this.sway,
    this.widthScale = 1.0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;
    final path = Path();
    final cx = size.width / 2;
    final sw = sway * size.width * 0.35;

    // Organic teardrop flame petal
    path.moveTo(cx, size.height);
    path.cubicTo(
      cx + size.width * 0.54 * widthScale + sw, size.height * 0.75,
      cx + size.width * 0.36 * widthScale + sw, size.height * 0.38,
      cx + sw * 0.5, 0,
    );
    path.cubicTo(
      cx - size.width * 0.36 * widthScale + sw, size.height * 0.38,
      cx - size.width * 0.54 * widthScale + sw, size.height * 0.75,
      cx, size.height,
    );
    path.close();

    paint.shader = LinearGradient(
      begin: Alignment.bottomCenter,
      end: Alignment.topCenter,
      colors: [baseColor, tipColor],
      stops: const [0.0, 1.0],
    ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_FlamePetalPainter old) =>
      old.sway != sway || old.baseColor != baseColor;
}

// ─── Diya Base (Clay Pot) CustomPainter — Skeuomorphic Red Terracotta ─────────

class _DiyaBasePainter extends CustomPainter {
  final DiyaTier tier;
  _DiyaBasePainter({required this.tier});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;
    final cx = size.width / 2;

    // 1. Rich Red Terracotta Body (Indian clay gradient)
    paint.shader = const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Color(0xFFE64A19), // Deep terracotta orange
        Color(0xFFD84315), // Crimson red clay
        Color(0xFF871C00), // Rich earthen shadow
      ],
      stops: [0.0, 0.45, 1.0],
    ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));

    final bowlPath = Path();
    bowlPath.moveTo(cx * 0.08, size.height * 0.22);
    bowlPath.quadraticBezierTo(0, size.height * 0.56, cx * 0.32, size.height);
    bowlPath.lineTo(cx * 1.68, size.height);
    bowlPath.quadraticBezierTo(size.width, size.height * 0.56, cx * 1.92, size.height * 0.22);
    bowlPath.quadraticBezierTo(cx, -size.height * 0.10, cx * 0.08, size.height * 0.22);
    bowlPath.close();
    canvas.drawPath(bowlPath, paint);

    // 2. Golden Filigree Lip Rim
    paint
      ..shader = null
      ..color = const Color(0xFFFFB300).withValues(alpha: 0.85);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, size.height * 0.16),
        width: size.width * 0.88,
        height: size.height * 0.26,
      ),
      paint,
    );

    // 3. Inner Warm Ghee/Oil Reservoir (Glossy golden-amber)
    paint.shader = const RadialGradient(
      colors: [
        Color(0xFFFF8F00), // Molten warm oil
        Color(0xFF5D1D00), // Deep reservoir shadow
      ],
      stops: [0.3, 1.0],
    ).createShader(Rect.fromLTWH(cx * 0.4, size.height * 0.2, size.width * 0.6, size.height * 0.3));

    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, size.height * 0.32),
        width: size.width * 0.65,
        height: size.height * 0.24,
      ),
      paint,
    );

    // 4. Specular Curved Highlights (Ceramic terracotta sheen)
    paint
      ..shader = null
      ..color = Colors.white.withValues(alpha: 0.32);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx * 0.52, size.height * 0.30),
        width: size.width * 0.24,
        height: size.height * 0.12,
      ),
      paint,
    );

    // 5. Traditional Carved Pot Grooves (Gold bead trim)
    final goldLine = Paint()
      ..color = const Color(0xFFFFC107).withValues(alpha: 0.70)
      ..strokeWidth = 1.4
      ..style = PaintingStyle.stroke;
    canvas.drawLine(
      Offset(cx * 0.35, size.height * 0.62),
      Offset(cx * 1.65, size.height * 0.62),
      goldLine,
    );
    canvas.drawLine(
      Offset(cx * 0.45, size.height * 0.78),
      Offset(cx * 1.55, size.height * 0.78),
      goldLine,
    );

    // 6. Wick holder base
    paint.color = const Color(0xFF260E04);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, size.height * 0.22),
        width: 10,
        height: 5,
      ),
      paint,
    );
  }

  @override
  bool shouldRepaint(_DiyaBasePainter old) => false;
}

// ─── Eternal Shimmer Overlay ──────────────────────────────────────────────────

class _EternalShimmer extends StatelessWidget {
  final double size;
  final double t;

  const _EternalShimmer({required this.size, required this.t});

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      blendMode: BlendMode.srcATop,
      shaderCallback: (bounds) => SweepGradient(
        center: Alignment.center,
        startAngle: t * math.pi * 2,
        endAngle: t * math.pi * 2 + math.pi * 2,
        colors: const [
          Color(0xFFFFD700),
          Color(0xFFFF3D00),
          Color(0xFFD500F9),
          Color(0xFF00E5FF),
          Color(0xFFFFD700),
        ],
      ).createShader(bounds),
      child: Container(
        width: size * 0.70,
        height: size * 1.05,
        color: Colors.white.withValues(alpha: 0.15),
      ),
    );
  }
}

// ─── Compact Diya Badge ────────────────────────────────────────────────────────

class DiyaStreakBadge extends StatelessWidget {
  final int days;
  final int freezeCount;
  final VoidCallback? onTap;

  const DiyaStreakBadge({
    super.key,
    required this.days,
    this.freezeCount = 0,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tier = diyaTierForDays(days);
    final baseColor = _flameBase(tier);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(0xFF1A0A02),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: baseColor.withValues(alpha: 0.65),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: baseColor.withValues(alpha: 0.35),
              blurRadius: 10,
              spreadRadius: 1,
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            DiyaFlameWidget(days: days, size: 22),
            const SizedBox(width: 6),
            Text(
              days <= 0 ? '—' : '${days}d',
              style: GoogleFonts.syne(
                fontSize: 13,
                fontWeight: FontWeight.w900,
                color: const Color(0xFFFFB300),
              ),
            ),
            if (freezeCount > 0) ...[
              const SizedBox(width: 4),
              const Icon(Icons.shield_rounded, size: 11, color: Color(0xFF64B5F6)),
            ],
          ],
        ),
      ),
    );
  }
}
