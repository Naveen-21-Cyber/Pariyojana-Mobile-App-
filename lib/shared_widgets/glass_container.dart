import 'dart:ui';
import 'package:flutter/material.dart';
import '../core/theme/velvet_colors.dart';

/// A premium glassmorphism container with frosted backdrop blur,
/// specular highlight gradient, and subtle refraction border.
class GlassContainer extends StatelessWidget {
  final Widget child;
  final double? width;
  final double? height;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double borderRadius;
  final double blurSigma;
  final Color? tintColor;
  final bool showSpecularHighlight;
  final bool showBorder;

  const GlassContainer({
    super.key,
    required this.child,
    this.width,
    this.height,
    this.padding,
    this.margin,
    this.borderRadius = 20.0,
    this.blurSigma = 8.0,
    this.tintColor,
    this.showSpecularHighlight = true,
    this.showBorder = true,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    // Pure-black OLED dark glass vs frosted daylight glass
    final fill = tintColor ??
        (isDark
            ? VelvetColors.darkBg.withValues(alpha: 0.90)
            : Colors.white.withValues(alpha: 0.88));

    return RepaintBoundary(
      child: Container(
        width: width,
        height: height,
        margin: margin,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(borderRadius),
          // ── Polish 2: Dual-Layer Glass Ambient Elevation ─────────────────────
          boxShadow: isDark
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.65),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ]
              : [
                  BoxShadow(
                    color: VelvetColors.cocoa.withValues(alpha: 0.08),
                    blurRadius: 18,
                    spreadRadius: 1,
                    offset: const Offset(0, 6),
                  ),
                  BoxShadow(
                    color: Colors.white.withValues(alpha: 0.4),
                    blurRadius: 10,
                    offset: const Offset(-1, -1),
                  ),
                ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(borderRadius),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: blurSigma.clamp(2.0, 10.0), sigmaY: blurSigma.clamp(2.0, 10.0)),
            child: Container(
              padding: padding,
              decoration: BoxDecoration(
                color: fill,
                borderRadius: BorderRadius.circular(borderRadius),
                // ── Polish 1: Edge-Lit Specular Highlight Border ────────────────
                border: showBorder
                    ? Border.all(
                        color: VelvetColors.border(context),
                        width: 1.0,
                      )
                    : null,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: isDark
                      ? [
                          Colors.white.withValues(alpha: 0.05),
                          Colors.white.withValues(alpha: 0.01),
                        ]
                      : [
                          Colors.white.withValues(alpha: 0.50),
                          Colors.white.withValues(alpha: 0.10),
                        ],
                ),
              ),
              child: Stack(
                children: [
                  // ── Polish 1: Top Specular Reflection Hairline ─────────────────
                  if (showSpecularHighlight)
                    Positioned(
                      top: 0,
                      left: 12,
                      right: 12,
                      height: 1.0,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              Colors.transparent,
                              Colors.white.withValues(alpha: isDark ? 0.40 : 0.85),
                              Colors.transparent,
                            ],
                          ),
                        ),
                      ),
                    ),
                  DefaultTextStyle.merge(
                    style: isDark ? const TextStyle(color: VelvetColors.darkText) : null,
                    child: child,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
