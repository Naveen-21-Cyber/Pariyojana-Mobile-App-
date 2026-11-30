import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vibration/vibration.dart';

class HapticService {
  static final HapticService _instance = HapticService._internal();
  factory HapticService() => _instance;
  HapticService._internal();

  bool _hasVibrator = true;  // optimistic default until initialize() runs
  bool _hasCustomSupport = false;
  bool _hapticsEnabled = true; // master toggle, synced from SharedPrefs

  /// Must be called once from main.dart before any haptic methods are used.
  Future<void> initialize() async {
    try {
      _hasVibrator = await Vibration.hasVibrator();
      _hasCustomSupport = await Vibration.hasCustomVibrationsSupport();
    } catch (_) {
      _hasVibrator = true;
      _hasCustomSupport = false;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      _hapticsEnabled = prefs.getBool('haptics_enabled') ?? true;
    } catch (_) {
      _hapticsEnabled = true;
    }
  }

  /// Reload the master toggle at runtime (called from Settings when user flips the switch).
  void setEnabled(bool enabled) {
    _hapticsEnabled = enabled;
    SharedPreferences.getInstance().then((p) => p.setBool('haptics_enabled', enabled));
  }

  bool get isEnabled => _hapticsEnabled;

  void _fire(int duration, {int amplitude = 180}) {
    if (!_hapticsEnabled) return;
    unawaited(HapticFeedback.lightImpact());
    if (!_hasVibrator) return;
    try {
      if (_hasCustomSupport && amplitude > 0) {
        unawaited(Vibration.vibrate(duration: duration, amplitude: amplitude));
      } else {
        unawaited(Vibration.vibrate(duration: duration));
      }
    } catch (e) {
      if (kDebugMode) debugPrint('[Haptic] vibrate error: $e');
    }
  }

  void _firePattern(List<int> pattern, {List<int> intensities = const []}) {
    if (!_hapticsEnabled) return;
    unawaited(HapticFeedback.selectionClick());
    if (!_hasVibrator) return;
    try {
      if (_hasCustomSupport && intensities.isNotEmpty) {
        unawaited(Vibration.vibrate(pattern: pattern, intensities: intensities));
      } else {
        unawaited(Vibration.vibrate(pattern: pattern));
      }
    } catch (e) {
      if (kDebugMode) debugPrint('[Haptic] pattern error: $e');
    }
  }

  /// Light tap — button presses, list item taps, tab switches.
  Future<void> lightTap() async => _fire(35, amplitude: 170);

  /// Mechanical tick — ultra-crisp micro-tick for dials, sliders, tumbler clicks, page swipes.
  Future<void> mechanicalTick() async {
    if (!_hapticsEnabled) return;
    unawaited(HapticFeedback.selectionClick());
    if (!_hasVibrator) return;
    try {
      unawaited(Vibration.vibrate(duration: 20, amplitude: 160));
    } catch (_) {}
  }

  /// Firm bass pulse — solid 65ms deep tactile strike for vault locks, biometric verification, AES-256 state updates.
  Future<void> firmBassPulse() async {
    if (!_hapticsEnabled) return;
    unawaited(HapticFeedback.mediumImpact());
    if (!_hasVibrator) return;
    try { unawaited(Vibration.vibrate(duration: 65, amplitude: 210)); } catch (_) {}
  }

  /// Spring snap — dual micro-pulse when a sheet settles or snaps into place.
  Future<void> springSnap() async => _firePattern([0, 20, 30, 25], intensities: [0, 160, 0, 190]);

  /// Vault lock pulse — heavy triple-step mechanical lock engagement sequence.
  Future<void> vaultLockPulse() async {
    if (!_hapticsEnabled) return;
    unawaited(HapticFeedback.heavyImpact());
    if (!_hasVibrator) return;
    try { unawaited(Vibration.vibrate(pattern: [0, 30, 35, 35, 40, 70], intensities: [0, 180, 0, 200, 0, 255])); } catch (_) {}
  }

  /// Turbo pulse — crescendo vibration for game streaks and spark fusion.
  Future<void> turboPulse() async {
    if (!_hapticsEnabled) return;
    unawaited(HapticFeedback.lightImpact());
    if (!_hasVibrator) return;
    try { unawaited(Vibration.vibrate(pattern: [0, 25, 25, 35, 30, 50], intensities: [0, 150, 0, 180, 0, 220])); } catch (_) {}
  }

  /// Tab switch — distinct subtle tactile click when switching bottom tabs.
  Future<void> tabSwitch() async {
    if (!_hapticsEnabled) return;
    unawaited(HapticFeedback.selectionClick());
    if (!_hasVibrator) return;
    try { unawaited(Vibration.vibrate(duration: 40, amplitude: 180)); } catch (_) {}
  }

  /// Selection click — toggles, chips, radio buttons.
  Future<void> selectionClick() async {
    if (!_hapticsEnabled) return;
    unawaited(HapticFeedback.selectionClick());
    if (!_hasVibrator) return;
    try { unawaited(Vibration.vibrate(duration: 35, amplitude: 170)); } catch (_) {}
  }

  /// Medium impact — card tap, selection confirmations.
  Future<void> mediumImpact() async {
    if (!_hapticsEnabled) return;
    unawaited(HapticFeedback.mediumImpact());
    if (!_hasVibrator) return;
    try { unawaited(Vibration.vibrate(duration: 55, amplitude: 200)); } catch (_) {}
  }

  /// Heavy impact — long press, important actions, delete.
  Future<void> heavyImpact() async {
    if (!_hapticsEnabled) return;
    unawaited(HapticFeedback.heavyImpact());
    if (!_hasVibrator) return;
    try { unawaited(Vibration.vibrate(duration: 85, amplitude: 255)); } catch (_) {}
  }

  /// Double pulse — double tap actions.
  Future<void> doublePulse() async => _firePattern([0, 40, 50, 40], intensities: [0, 170, 0, 190]);

  /// Success pattern — 3 quick pulses for task completion.
  Future<void> successPattern() async {
    if (!_hapticsEnabled) return;
    unawaited(HapticFeedback.mediumImpact());
    if (!_hasVibrator) return;
    try { unawaited(Vibration.vibrate(pattern: [0, 35, 40, 35, 40, 40], intensities: [0, 170, 0, 190, 0, 230])); } catch (_) {}
  }

  /// Warning pulse — single long rumble for alerts.
  Future<void> warningPulse() async {
    if (!_hapticsEnabled) return;
    unawaited(HapticFeedback.vibrate());
    if (!_hasVibrator) return;
    try { unawaited(Vibration.vibrate(duration: 160, amplitude: 230)); } catch (_) {}
  }

  /// Notification buzz — distinct pattern.
  Future<void> notificationBuzz() async => _firePattern([0, 80, 100, 80], intensities: [0, 200, 0, 220]);

  /// Error/rejection haptic.
  Future<void> errorBuzz() async {
    if (!_hapticsEnabled) return;
    unawaited(HapticFeedback.heavyImpact());
    if (!_hasVibrator) return;
    try { unawaited(Vibration.vibrate(pattern: [0, 60, 40, 60, 40, 90], intensities: [0, 200, 0, 200, 0, 255])); } catch (_) {}
  }

  /// Long-press reveal pattern.
  Future<void> jokeReveal() async {
    if (!_hapticsEnabled) return;
    unawaited(HapticFeedback.mediumImpact());
    if (!_hasVibrator) return;
    try { unawaited(Vibration.vibrate(pattern: [0, 30, 40, 45, 40, 75], intensities: [0, 160, 0, 190, 0, 240])); } catch (_) {}
  }

  /// Cancel any ongoing vibration.
  Future<void> cancel() async {
    try {
      await Vibration.cancel();
    } catch (_) {}
  }
}

/// Returns the pre-initialised singleton — same instance that main.dart called
/// `initialize()` on. NEVER creates a new HapticService() directly via the provider.
final hapticServiceProvider = Provider<HapticService>((ref) => HapticService._instance);
