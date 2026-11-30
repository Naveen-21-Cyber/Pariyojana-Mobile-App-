import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../core/theme/velvet_colors.dart';

enum VelvetSnackBarType { success, error, info, warning, cosmic }

OverlayEntry? _currentVelvetSnackBarEntry;

class VelvetSnackBar {
  VelvetSnackBar._();

  /// Immediately dismisses and removes any active VelvetSnackBar overlay toast.
  static void dismiss() {
    if (_currentVelvetSnackBarEntry != null) {
      try {
        if (_currentVelvetSnackBarEntry!.mounted) {
          _currentVelvetSnackBarEntry!.remove();
        }
      } catch (_) {}
      _currentVelvetSnackBarEntry = null;
    }
  }

  static void showSuccess(
    BuildContext context,
    String message, {
    Duration duration = const Duration(seconds: 3),
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    _show(context, message: message, type: VelvetSnackBarType.success, duration: duration, actionLabel: actionLabel, onAction: onAction);
  }

  static void showError(
    BuildContext context,
    String message, {
    Duration duration = const Duration(seconds: 4),
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    _show(context, message: message, type: VelvetSnackBarType.error, duration: duration, actionLabel: actionLabel, onAction: onAction);
  }

  static void showInfo(
    BuildContext context,
    String message, {
    Duration duration = const Duration(seconds: 3),
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    _show(context, message: message, type: VelvetSnackBarType.info, duration: duration, actionLabel: actionLabel, onAction: onAction);
  }

  static void showWarning(
    BuildContext context,
    String message, {
    Duration duration = const Duration(seconds: 4),
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    _show(context, message: message, type: VelvetSnackBarType.warning, duration: duration, actionLabel: actionLabel, onAction: onAction);
  }

  static void showCosmic(
    BuildContext context,
    String message, {
    Duration duration = const Duration(seconds: 4),
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    _show(context, message: message, type: VelvetSnackBarType.cosmic, duration: duration, actionLabel: actionLabel, onAction: onAction);
  }

  static void _show(
    BuildContext context, {
    required String message,
    required VelvetSnackBarType type,
    required Duration duration,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    if (!context.mounted) return;

    // Haptic feedback
    try {
      if (type == VelvetSnackBarType.error) {
        HapticFeedback.heavyImpact();
      } else {
        HapticFeedback.lightImpact();
      }
    } catch (_) {}

    // True Glassmorphic Frosted Capsule Pill Design
    final cardWidget = buildGlassCard(
      context,
      message: message,
      type: type,
      actionLabel: actionLabel,
      onAction: onAction,
    );

    // 1. Primary: Root OverlayEntry (always floats ABOVE all modal sheets, dialogs, keyboards)
    try {
      final overlay = Overlay.maybeOf(context, rootOverlay: true) ?? Overlay.maybeOf(context);
      if (overlay != null) {
        if (_currentVelvetSnackBarEntry != null) {
          try {
            _currentVelvetSnackBarEntry!.remove();
          } catch (_) {}
          _currentVelvetSnackBarEntry = null;
        }

        late OverlayEntry entry;
        entry = OverlayEntry(
          builder: (ctx) {
            final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;
            final bottomPadding = bottomInset > 0 ? bottomInset + 16 : 84.0;

            return Positioned(
              left: 16,
              right: 16,
              bottom: bottomPadding,
              child: SafeArea(
                child: Material(
                  color: Colors.transparent,
                  elevation: 100,
                  child: _VelvetOverlayToast(
                    duration: duration,
                    onDismissed: () {
                      if (_currentVelvetSnackBarEntry == entry) {
                        try {
                          if (entry.mounted) {
                            entry.remove();
                          }
                        } catch (_) {}
                        _currentVelvetSnackBarEntry = null;
                      }
                    },
                    child: cardWidget,
                  ),
                ),
              ),
            );
          },
        );

        _currentVelvetSnackBarEntry = entry;
        overlay.insert(entry);
        return;
      }
    } catch (_) {}

    // 2. Fallback: ScaffoldMessenger (only if no Overlay is found)
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger != null) {
      try {
        messenger.clearSnackBars();
        messenger.showSnackBar(
          SnackBar(
            content: cardWidget,
            backgroundColor: Colors.transparent,
            elevation: 0,
            behavior: SnackBarBehavior.floating,
            margin: const EdgeInsets.only(bottom: 74, left: 16, right: 16),
            padding: EdgeInsets.zero,
            duration: duration,
          ),
        );
      } catch (_) {}
    }
  }

  static Widget buildGlassCard(
    BuildContext context, {
    required String message,
    required VelvetSnackBarType type,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final Color badgeColor;
    final IconData icon;
    final String typeLabel;

    switch (type) {
      case VelvetSnackBarType.success:
        badgeColor = const Color(0xFF10B981);
        icon = Icons.check_circle_rounded;
        typeLabel = 'SUCCESS';
        break;
      case VelvetSnackBarType.error:
        badgeColor = const Color(0xFFEF4444);
        icon = Icons.error_rounded;
        typeLabel = 'ALERT';
        break;
      case VelvetSnackBarType.warning:
        badgeColor = const Color(0xFFF59E0B);
        icon = Icons.warning_amber_rounded;
        typeLabel = 'NOTICE';
        break;
      case VelvetSnackBarType.cosmic:
        badgeColor = const Color(0xFFA855F7);
        icon = Icons.auto_awesome_rounded;
        typeLabel = 'COSMIC';
        break;
      case VelvetSnackBarType.info:
        badgeColor = VelvetColors.periwinkle;
        icon = Icons.info_rounded;
        typeLabel = 'INFO';
        break;
    }

    final badgeFg = VelvetColors.bannerText(context, badgeColor);

    return RepaintBoundary(
      child: Center(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              constraints: const BoxConstraints(maxWidth: 440),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: isDark
                      ? [
                          VelvetColors.darkCard.withValues(alpha: 0.94),
                          VelvetColors.darkBg.withValues(alpha: 0.92),
                        ]
                      : [
                          Colors.white.withValues(alpha: 0.96),
                          VelvetColors.lightBg.withValues(alpha: 0.94),
                        ],
                ),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: badgeColor.withValues(alpha: isDark ? 0.42 : 0.32),
                  width: 1.3,
                ),
                boxShadow: [
                  BoxShadow(
                    color: badgeColor.withValues(alpha: isDark ? 0.28 : 0.14),
                    blurRadius: 20,
                    offset: const Offset(0, 4),
                  ),
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.60 : 0.09),
                    blurRadius: 24,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: badgeColor.withValues(alpha: isDark ? 0.22 : 0.15),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: badgeColor.withValues(alpha: 0.45),
                        width: 1,
                      ),
                    ),
                    child: Icon(icon, color: badgeColor, size: 16),
                  ),
                  const SizedBox(width: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: badgeColor.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      typeLabel,
                      style: TextStyle(
                        fontFamily: GoogleFonts.ubuntu().fontFamily,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w900,
                        color: badgeFg,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      message,
                      style: TextStyle(
                        fontFamily: GoogleFonts.ubuntu().fontFamily,
                        color: VelvetColors.textPrimary(context),
                        fontWeight: FontWeight.w600,
                        fontSize: 12.5,
                        decoration: TextDecoration.none,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (actionLabel != null && onAction != null) ...[
                    const SizedBox(width: 8),
                    TextButton(
                      style: TextButton.styleFrom(
                        foregroundColor: badgeFg,
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: () {
                        dismiss();
                        onAction();
                      },
                      child: Text(
                        actionLabel,
                        style: TextStyle(
                          fontFamily: GoogleFonts.ubuntu().fontFamily,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ),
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

class _VelvetOverlayToast extends StatefulWidget {
  final Widget child;
  final Duration duration;
  final VoidCallback onDismissed;

  const _VelvetOverlayToast({
    required this.child,
    required this.duration,
    required this.onDismissed,
  });

  @override
  State<_VelvetOverlayToast> createState() => _VelvetOverlayToastState();
}

class _VelvetOverlayToastState extends State<_VelvetOverlayToast>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _fadeAnim;
  late final Animation<Offset> _slideAnim;
  late final Animation<double> _scaleAnim;
  Timer? _dismissTimer;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
      reverseDuration: const Duration(milliseconds: 220),
    );

    _fadeAnim = CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic);
    _slideAnim = Tween<Offset>(
      begin: const Offset(0, 0.4),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic));
    _scaleAnim = Tween<double>(begin: 0.92, end: 1.0)
        .animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeOutBack));

    _ctrl.forward();

    _dismissTimer = Timer(widget.duration, () {
      if (mounted) {
        _ctrl.reverse().then((_) {
          widget.onDismissed();
        });
      }
    });
  }

  @override
  void dispose() {
    _dismissTimer?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dismissible(
      key: const Key('velvet_toast_dismissible'),
      direction: DismissDirection.horizontal,
      onDismissed: (_) {
        widget.onDismissed();
      },
      child: FadeTransition(
        opacity: _fadeAnim,
        child: SlideTransition(
          position: _slideAnim,
          child: ScaleTransition(
            scale: _scaleAnim,
            child: widget.child,
          ),
        ),
      ),
    );
  }
}
