import 'package:flutter/foundation.dart';
import 'package:flutter_displaymode/flutter_displaymode.dart';

/// Applies and manages high display refresh rates (60Hz, 90Hz, 120Hz, 144Hz, 165Hz).
///
/// Ensures the Android Window is locked to the panel's maximum refresh rate
/// and provides live telemetry on active mode and supported hardware modes.
class DisplayModeService {
  /// Applies the highest refresh rate supported by the physical display panel.
  ///
  /// Filters out transient/auto mode 0, sorts descending by refreshRate (Hz),
  /// and uses resolution as tiebreaker.
  static Future<void> applyHighestRefreshRate() async {
    try {
      final modes = await FlutterDisplayMode.supported;
      if (modes.isEmpty) return;

      // Filter out auto/virtual modes (id: 0, refreshRate: 0.0)
      final validModes = modes.where((m) => m.id != 0 && m.refreshRate > 0).toList();
      if (validModes.isEmpty) return;

      // Sort by highest refresh rate first, then highest resolution as tiebreaker.
      validModes.sort((a, b) {
        final hz = b.refreshRate.compareTo(a.refreshRate);
        if (hz != 0) return hz;
        return (b.width * b.height).compareTo(a.width * a.height);
      });

      final bestMode = validModes.first;
      await FlutterDisplayMode.setPreferredMode(bestMode);
      debugPrint('[DisplayMode] Applied ${bestMode.refreshRate.toStringAsFixed(1)}Hz (${bestMode.width}x${bestMode.height})');
    } catch (e) {
      // Non-fatal: device may not support mode switching or is running in headless test
      debugPrint('[DisplayMode] Could not set preferred mode: $e');
    }
  }

  /// Fetches the currently active hardware display mode.
  static Future<DisplayMode?> getActiveMode() async {
    try {
      return await FlutterDisplayMode.active;
    } catch (e) {
      debugPrint('[DisplayMode] Could not fetch active mode: $e');
      return null;
    }
  }

  /// Fetches the currently active refresh rate in Hz (e.g. 60.0, 90.0, 120.0, 144.0, 165.0).
  ///
  /// Returns 60.0 as safe fallback if platform call fails.
  static Future<double> getActiveRefreshRate() async {
    try {
      final mode = await FlutterDisplayMode.active;
      if (mode.refreshRate > 0) return mode.refreshRate;
    } catch (_) {}
    return 60.0;
  }

  /// Returns all valid physical display modes supported by the device panel,
  /// sorted from highest refresh rate to lowest.
  static Future<List<DisplayMode>> getSupportedModes() async {
    try {
      final modes = await FlutterDisplayMode.supported;
      final valid = modes.where((m) => m.id != 0 && m.refreshRate > 0).toList();
      valid.sort((a, b) {
        final hz = b.refreshRate.compareTo(a.refreshRate);
        if (hz != 0) return hz;
        return (b.width * b.height).compareTo(a.width * a.height);
      });
      return valid;
    } catch (e) {
      debugPrint('[DisplayMode] Could not fetch supported modes: $e');
      return const [];
    }
  }

  /// Checks whether the display is currently running at a high refresh rate (>= 89Hz).
  static Future<bool> isHighRefreshRateActive() async {
    final hz = await getActiveRefreshRate();
    return hz >= 89.0;
  }

  /// Returns the frame budget duration for a target refresh rate in milliseconds.
  /// (e.g., 60Hz -> 16.67ms, 90Hz -> 11.11ms, 120Hz -> 8.33ms, 144Hz -> 6.94ms, 165Hz -> 6.06ms)
  static double frameBudgetMsForHz(double hz) {
    if (hz <= 0) return 16.67;
    return 1000.0 / hz;
  }
}
