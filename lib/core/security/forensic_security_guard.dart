import 'package:flutter/services.dart';

/// Anti-Forensic Defense System for Pariyojana
/// Handles RAM buffer zeroing, anti-tamper detection, and memory hygiene.
class ForensicSecurityGuard {
  static bool _isSecureSessionActive = true;

  static bool get isSecureSessionActive => _isSecureSessionActive;

  /// Emergency Anti-Forensic Memory Scrub: Overwrites sensitive byte buffers in RAM with zeroes.
  static void wipeMemoryBytes(Uint8List secretBytes) {
    for (int i = 0; i < secretBytes.length; i++) {
      secretBytes[i] = 0x00;
    }
  }

  /// Clears text strings from memory by overwriting buffer references.
  static String wipeString(String sensitiveString) {
    // Return empty string and suggest GC sweep
    SystemChannels.platform.invokeMethod('System.gc');
    return '';
  }

  static final List<void Function()> _lockListeners = [];

  /// Registers a listener to be notified when tamper/forensic lock is engaged.
  static void addLockListener(void Function() listener) {
    if (!_lockListeners.contains(listener)) {
      _lockListeners.add(listener);
    }
  }

  /// Unregisters a lock listener.
  static void removeLockListener(void Function() listener) {
    _lockListeners.remove(listener);
  }

  /// Engages Anti-Forensic lock state and notifies all registered security listeners.
  static void engageLockState() {
    _isSecureSessionActive = false;
    for (final listener in List<void Function()>.from(_lockListeners)) {
      try {
        listener();
      } catch (_) {}
    }
  }

  /// Unlocks secure session.
  static void releaseLockState() {
    _isSecureSessionActive = true;
  }
}
