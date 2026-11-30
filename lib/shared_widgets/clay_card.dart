import 'package:flutter/material.dart';
import '../core/haptics/haptic_service.dart';
import '../core/theme/velvet_colors.dart';

class ClayCard extends StatefulWidget {
  final Widget child;
  final Color color;
  final double borderRadius;
  final double depth;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double? width;
  final double? height;
  final VoidCallback? onTap;

  const ClayCard({
    super.key,
    required this.child,
    this.color = VelvetColors.clayTan,
    this.borderRadius = 28.0,
    this.depth = 8.0,
    this.padding = const EdgeInsets.all(20.0),
    this.margin,
    this.width,
    this.height,
    this.onTap,
  });

  @override
  State<ClayCard> createState() => _ClayCardState();
}

class _ClayCardState extends State<ClayCard> {
  bool _isPressed = false;

  void _resetPress() {
    if (_isPressed) {
      setState(() => _isPressed = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final depth = _isPressed ? widget.depth * 0.25 : widget.depth;
    final scale = _isPressed ? 0.975 : 1.0;

    // Adapt color for Dark Mode if card has light/cream color
    Color effectiveColor = widget.color;
    if (isDark) {
      if (widget.color == VelvetColors.cream ||
          widget.color == VelvetColors.clayTan ||
          widget.color == Colors.white ||
          widget.color == VelvetColors.lightBg ||
          widget.color == VelvetColors.lightSurface ||
          widget.color == VelvetColors.lightCard ||
          widget.color == VelvetColors.lightCardRich ||
          widget.color == const Color(0xFFFFFBF7)) {
        effectiveColor = VelvetColors.darkCard;
      }
    }

    // ── Polish 2: Claymorphic Dual-Layer Physical Shadows ───────────────────────
    // Layer 1: Crisp contact shadow directly beneath the physical card.
    // Layer 2: Wide ambient occlusion dispersion for floating elevation.
    // Layer 3: Top-left specular bounce rim for natural physical extrusion.
    final shadowList = isDark
        ? [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.65),
              blurRadius: depth * 0.9,
              offset: Offset(0, depth * 0.45),
            ),
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.70),
              blurRadius: depth * 2.8,
              spreadRadius: depth * 0.08,
              offset: Offset(0, depth * 1.2),
            ),
            BoxShadow(
              color: Colors.white.withValues(alpha: 0.08),
              blurRadius: depth * 0.5,
              offset: Offset(-depth * 0.35, -depth * 0.35),
            ),
          ]
        : [
            BoxShadow(
              color: VelvetColors.cocoa.withValues(alpha: 0.10),
              blurRadius: depth * 0.8,
              offset: Offset(0, depth * 0.4),
            ),
            BoxShadow(
              color: VelvetColors.cocoa.withValues(alpha: 0.06),
              blurRadius: depth * 2.6,
              spreadRadius: depth * 0.15,
              offset: Offset(0, depth * 1.1),
            ),
            BoxShadow(
              color: Colors.white.withValues(alpha: 0.85),
              blurRadius: depth * 0.6,
              offset: Offset(-depth * 0.35, -depth * 0.35),
            ),
          ];

    // ── Polish 5: Spring-Physics Easing Curves ─────────────────────────────────
    final cardWidget = AnimatedContainer(
      duration: Duration(milliseconds: _isPressed ? 60 : 160),
      curve: _isPressed ? Curves.easeInCubic : Curves.easeOutBack,
      width: widget.width,
      height: widget.height,
      margin: widget.margin,
      transformAlignment: Alignment.center,
      transform: Matrix4.identity()
        // ignore: deprecated_member_use
        ..scale(scale),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: effectiveColor,
        borderRadius: BorderRadius.circular(widget.borderRadius),
        // ── Polish 1: Edge-Lit Specular Highlight Border ────────────────────────
        border: Border.all(
          color: VelvetColors.border(context),
          width: 1.0,
        ),
        boxShadow: shadowList,
      ),
      child: Stack(
        children: [
          // ── Polish 1: Top Specular Light Sheen Overlay ─────────────────────────
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 24,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(widget.borderRadius),
                    topRight: Radius.circular(widget.borderRadius),
                  ),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.white.withValues(alpha: isDark ? 0.04 : 0.25),
                      Colors.white.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Container(
            padding: widget.padding,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(widget.borderRadius),
            ),
            child: IconTheme.merge(
              data: IconThemeData(
                color: VelvetColors.iconColor(context),
              ),
              child: DefaultTextStyle.merge(
                style: TextStyle(
                  color: VelvetColors.textPrimary(context),
                ),
                child: Material(
                  type: MaterialType.transparency,
                  child: widget.child,
                ),
              ),
            ),
          ),
        ],
      ),
    );

    if (widget.onTap == null) {
      return cardWidget;
    }

    return GestureDetector(
      onTapDown: (_) {
        // ── Polish 4: Tactile Haptic Texture Differentiation ─────────────────
        HapticService().mechanicalTick();
        setState(() => _isPressed = true);
      },
      onTapUp: (_) => _resetPress(),
      onTapCancel: () => _resetPress(),
      onTap: widget.onTap,
      child: cardWidget,
    );
  }
}
