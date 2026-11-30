import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../theme/velvet_colors.dart';
import 'fps_monitor.dart';

/// Draggable, glassmorphic floating HUD badge showing real-time FPS,
/// hardware display refresh rate (Hz), and UI/GPU frame rendering latencies.
class FpsOverlayBadge extends ConsumerStatefulWidget {
  const FpsOverlayBadge({super.key});

  @override
  ConsumerState<FpsOverlayBadge> createState() => _FpsOverlayBadgeState();
}

class _FpsOverlayBadgeState extends ConsumerState<FpsOverlayBadge> {
  Offset _position = const Offset(16, 52);
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final isVisible = ref.watch(fpsOverlayVisibleProvider);
    if (!isVisible) return const SizedBox.shrink();

    final metrics = ref.watch(fpsMetricsProvider);
    final screenSize = MediaQuery.of(context).size;

    // Color code: Mint for high performance (>=85% of display Hz or >=90 FPS), Coral/Amber otherwise
    final isGood = metrics.fps >= (metrics.displayHz * 0.85) || metrics.fps >= 90.0;
    final statusColor = isGood ? VelvetColors.mint : VelvetColors.coralPeach;

    return Positioned(
      left: _position.dx.clamp(8.0, screenSize.width - 180.0),
      top: _position.dy.clamp(32.0, screenSize.height - 120.0),
      child: GestureDetector(
        onPanUpdate: (details) {
          setState(() {
            _position += details.delta;
          });
        },
        onTap: () {
          setState(() {
            _expanded = !_expanded;
          });
        },
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xE6101018),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: statusColor.withValues(alpha: 0.6),
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.4),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: statusColor,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: statusColor.withValues(alpha: 0.8),
                              blurRadius: 6,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${metrics.fps > 0 ? metrics.fps.toStringAsFixed(1) : metrics.displayHz.toStringAsFixed(0)} FPS',
                        style: TextStyle(
                          color: statusColor,
                          fontWeight: FontWeight.w900,
                          fontSize: 13,
                          letterSpacing: 0.4,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '${metrics.displayHz.toStringAsFixed(0)}Hz',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontWeight: FontWeight.bold,
                            fontSize: 10,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      GestureDetector(
                        onTap: () => ref.read(fpsOverlayVisibleProvider.notifier).state = false,
                        child: Container(
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.08),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.close_rounded, size: 12, color: Colors.white54),
                        ),
                      ),
                    ],
                  ),
                  if (_expanded) ...[
                    const SizedBox(height: 6),
                    Container(
                      height: 1,
                      width: 140,
                      color: Colors.white.withValues(alpha: 0.1),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Frame: ${metrics.frameTimeMs}ms / ${metrics.budgetMs}ms',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 9.5,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'UI: ${metrics.buildTimeMs}ms • GPU: ${metrics.rasterTimeMs}ms',
                      style: const TextStyle(
                        color: Colors.white54,
                        fontSize: 9.5,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                    if (metrics.jankPercent > 0) ...[
                      const SizedBox(height: 2),
                      Text(
                        'Jank: ${metrics.jankPercent}%',
                        style: TextStyle(
                          color: VelvetColors.coralPeach.withValues(alpha: 0.9),
                          fontSize: 9.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
