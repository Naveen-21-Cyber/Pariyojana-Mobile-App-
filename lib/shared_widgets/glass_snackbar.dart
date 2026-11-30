import 'package:flutter/material.dart';
import 'velvet_snack_bar.dart';
export 'velvet_snack_bar.dart';

/// Premium VelvetSnackBar redirection wrapper.
/// Ensures 100% of snackbars across the entire app render floating VelvetSnackBar gradient popups.

void showGlassSnackBar(
  BuildContext context, {
  required String message,
  IconData icon = Icons.check_circle_rounded,
  Color iconColor = const Color(0xFF4CAF50),
  Duration duration = const Duration(seconds: 3),
  Color? accentColor,
  String? actionLabel,
  VoidCallback? onAction,
}) {
  if (!context.mounted) return;
  VelvetSnackBar.showSuccess(context, message, duration: duration, actionLabel: actionLabel, onAction: onAction);
}

/// Error variant.
void showGlassErrorSnackBar(BuildContext context, {required String message, String? actionLabel, VoidCallback? onAction}) {
  VelvetSnackBar.showError(context, message, actionLabel: actionLabel, onAction: onAction);
}

/// Warning variant.
void showGlassWarningSnackBar(BuildContext context, {required String message, String? actionLabel, VoidCallback? onAction}) {
  VelvetSnackBar.showWarning(context, message, actionLabel: actionLabel, onAction: onAction);
}

/// Info variant.
void showGlassInfoSnackBar(BuildContext context, {required String message, String? actionLabel, VoidCallback? onAction}) {
  VelvetSnackBar.showInfo(context, message, actionLabel: actionLabel, onAction: onAction);
}

/// Cosmic variant.
void showGlassCosmicSnackBar(BuildContext context, {required String message, String? actionLabel, VoidCallback? onAction}) {
  VelvetSnackBar.showCosmic(context, message, actionLabel: actionLabel, onAction: onAction);
}

class GlassSnackBar {
  static void show(
    BuildContext context,
    String message, {
    IconData icon = Icons.check_circle_rounded,
    Color iconColor = const Color(0xFF4CAF50),
    String? actionLabel,
    VoidCallback? onAction,
    Duration duration = const Duration(seconds: 4),
  }) {
    VelvetSnackBar.showSuccess(context, message, duration: duration, actionLabel: actionLabel, onAction: onAction);
  }

  static void showWarning(
    BuildContext context,
    String message, {
    String? actionLabel,
    VoidCallback? onAction,
    Duration duration = const Duration(seconds: 4),
  }) {
    VelvetSnackBar.showWarning(context, message, duration: duration, actionLabel: actionLabel, onAction: onAction);
  }

  static void showError(
    BuildContext context,
    String message, {
    String? actionLabel,
    VoidCallback? onAction,
    Duration duration = const Duration(seconds: 4),
  }) {
    VelvetSnackBar.showError(context, message, duration: duration, actionLabel: actionLabel, onAction: onAction);
  }

  static void showCosmic(
    BuildContext context,
    String message, {
    String? actionLabel,
    VoidCallback? onAction,
    Duration duration = const Duration(seconds: 4),
  }) {
    VelvetSnackBar.showCosmic(context, message, duration: duration, actionLabel: actionLabel, onAction: onAction);
  }

  /// Async-safe variant: takes a pre-captured [ScaffoldMessengerState]
  /// instead of [BuildContext], safe to call after awaits.
  static void showFromMessenger(
    ScaffoldMessengerState messenger,
    String message, {
    Duration duration = const Duration(seconds: 4),
    VelvetSnackBarType type = VelvetSnackBarType.info,
  }) {
    if (!messenger.mounted) return;
    try {
      messenger.clearSnackBars();
      messenger.showSnackBar(
        SnackBar(
          content: VelvetSnackBar.buildGlassCard(
            messenger.context,
            message: message,
            type: type,
          ),
          backgroundColor: Colors.transparent,
          elevation: 0,
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.only(bottom: 74, left: 16, right: 16),
          padding: EdgeInsets.zero,
          duration: duration,
        ),
      );
    } catch (_) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          duration: duration,
        ),
      );
    }
  }
}
