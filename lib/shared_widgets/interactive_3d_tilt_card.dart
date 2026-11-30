import 'package:flutter/material.dart';
import 'package:vector_math/vector_math_64.dart' as vmath;
import 'package:vibration/vibration.dart';
import '../core/theme/velvet_colors.dart';

/// 3D perspective tilt card with bounded layout constraints and TalkBack/Semantics
/// safety guards to prevent non-finite bounding rect assertions on Android 13/Realme devices.
class Interactive3DTiltCard extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;

  const Interactive3DTiltCard({
    super.key,
    required this.child,
    this.onTap,
  });

  @override
  State<Interactive3DTiltCard> createState() => _Interactive3DTiltCardState();
}

class _Interactive3DTiltCardState extends State<Interactive3DTiltCard> {
  double _rotateX = 0.0;
  double _rotateY = 0.0;
  double _scale = 1.0;
  bool _isHovered = false;

  void _onPointerMove(PointerMoveEvent event, Size size) {
    if (!size.width.isFinite || size.width <= 0 || !size.height.isFinite || size.height <= 0) {
      return;
    }
    final halfW = size.width / 2;
    final halfH = size.height / 2;
    final dx = ((event.localPosition.dx - halfW) / halfW).clamp(-1.0, 1.0);
    final dy = ((event.localPosition.dy - halfH) / halfH).clamp(-1.0, 1.0);

    if (!dx.isFinite || !dy.isFinite) return;

    setState(() {
      _rotateX = -dy * 0.18; // Subdued, finite tilt to avoid non-finite projective bounds
      _rotateY = dx * 0.18;
      _scale = 0.98;
      _isHovered = true;
    });
  }

  void _onPointerReset() {
    if (!_isHovered && _rotateX == 0.0 && _rotateY == 0.0 && _scale == 1.0) return;
    setState(() {
      _rotateX = 0.0;
      _rotateY = 0.0;
      _scale = 1.0;
      _isHovered = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final safeWidth = constraints.maxWidth.isFinite && constraints.maxWidth > 0
            ? constraints.maxWidth
            : 300.0;
        final safeHeight = constraints.maxHeight.isFinite && constraints.maxHeight > 0
            ? constraints.maxHeight
            : 220.0;
        final size = Size(safeWidth, safeHeight);

        Matrix4 transformMatrix;
        if (_isHovered && (_rotateX != 0.0 || _rotateY != 0.0 || _scale != 1.0)) {
          transformMatrix = Matrix4.identity()
            ..setEntry(3, 2, 0.0008) // Subtle perspective depth
            ..rotateX(_rotateX)
            ..rotateY(_rotateY)
            ..scaleByVector3(vmath.Vector3(_scale, _scale, 1.0));
        } else {
          transformMatrix = Matrix4.identity();
        }

        return Listener(
          onPointerDown: (e) {
            setState(() {
              _scale = 0.98;
              _isHovered = true;
            });
          },
          onPointerMove: (e) => _onPointerMove(e, size),
          onPointerUp: (_) => _onPointerReset(),
          onPointerCancel: (_) => _onPointerReset(),
          child: GestureDetector(
            onTap: () async {
              try {
                final hasVib = await Vibration.hasVibrator();
                if (hasVib == true) {
                  await Vibration.vibrate(duration: 50, amplitude: 220);
                }
              } catch (_) {}
              widget.onTap?.call();
            },
            child: Semantics(
              container: true,
              child: RepaintBoundary(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 120),
                  curve: Curves.easeOutCubic,
                  transform: transformMatrix,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: _isHovered
                        ? [
                            BoxShadow(
                              color: VelvetColors.coralPeach.withValues(alpha: 0.4),
                              blurRadius: 20,
                              spreadRadius: 2,
                              offset: Offset(-_rotateY * 30, _rotateX * 30),
                            ),
                            BoxShadow(
                              color: VelvetColors.periwinkle.withValues(alpha: 0.3),
                              blurRadius: 30,
                              spreadRadius: 4,
                            ),
                          ]
                        : [],
                  ),
                  child: widget.child,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
