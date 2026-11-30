import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:freerasp/freerasp.dart';
import 'forensic_security_guard.dart';
import 'hybrid_cert_pin_service.dart';


class TalsecRaspService {
  static bool _initialized = false;

  static Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;

    if (kIsWeb) return;

    try {
      final config = TalsecConfig(
        androidConfig: AndroidConfig(
          packageName: 'com.navii.pariyojana',
          signingCertHashes: [
            // Production SHA-256 signing certificate fingerprints (base64)
            // Upload Keystore SHA-256: 8D:AD:0D:04:A5:0B:26:D1:B6:DD:E6:FC:CB:DE:C1:C4:A2:52:DF:06:36:18:9A:D4:57:53:B1:95:A4:57:E5:50
            // Source of truth: lib/core/security/hybrid_cert_pin_service.dart
            kAppSigningCertBase64,
            kPlayAppSigningCertBase64,
          ],
          supportedStores: ['com.android.vending'],
        ),
        iosConfig: IOSConfig(
          bundleIds: ['com.navii.pariyojana'],
          teamId: 'NAVII00000',
        ),
        watcherMail: ['pariyojanaofficial2026', 'gmail.com'].join('@'),
        isProd: kReleaseMode,
      );

      final callback = ThreatCallback(
        // ── CRITICAL THREATS: engage lock + terminate ────────────────────────
        onAppIntegrity: () {
          // Repackaged / tampered APK — terminate immediately in production.
          if (kDebugMode) debugPrint('[RASP] App integrity alert');
          ForensicSecurityGuard.engageLockState();
          if (kReleaseMode) _terminateApp();
        },
        onHooks: () {
          // Frida / Xposed / hooking framework — terminate immediately.
          if (kDebugMode) debugPrint('[RASP] Hooking framework detected');
          ForensicSecurityGuard.engageLockState();
          if (kReleaseMode) _terminateApp();
        },
        onPrivilegedAccess: () {
          // Rooted device — engage vault lock. Do NOT terminate (user may
          // knowingly root their own device; terminating would break legitimate use).
          // Lock state prevents vault decryption key from being released.
          if (kDebugMode) debugPrint('[RASP] Root/privileged access detected');
          ForensicSecurityGuard.engageLockState();
        },

        // ── NON-CRITICAL THREATS: log only ─────────────────────────────────
        onObfuscationIssues: () {
          // Fires in dev builds where R8 obfuscation is off — expected behaviour.
          if (kDebugMode) debugPrint('[RASP] Obfuscation issue (expected in debug)');
        },
        onDebug: () {
          // Debugger attached — lock vault in release, allow in debug.
          if (kDebugMode) debugPrint('[RASP] Debugger attached');
          if (kReleaseMode) ForensicSecurityGuard.engageLockState();
        },
        onDeviceBinding: () {
          if (kDebugMode) debugPrint('[RASP] Device binding alert');
        },
        onSecureHardwareNotAvailable: () {
          // Some budget phones lack a TEE — log only, don't block the app.
          if (kDebugMode) debugPrint('[RASP] Secure hardware keystore unavailable');
        },
        onSimulator: () {
          // ── HYPERVISOR / EMULATOR BYPASS ──────────────────────────────────
          // Release build running in an emulator, QEMU, Genymotion, or any
          // hypervisor-backed environment → automated analysis / dynamic attack.
          // Engage vault lock + terminate immediately in production.
          if (kDebugMode) {
            debugPrint('[RASP] Simulator/Hypervisor environment detected');
          } else {
            ForensicSecurityGuard.engageLockState();
            _terminateApp();
          }
        },
      );

      await Talsec.instance.attachListener(callback);
      await Talsec.instance.start(config);
      if (kDebugMode) debugPrint('[RASP] FreeRASP armed successfully.');
    } catch (e) {
      // Gracefully catch dev-environment exceptions (emulators, unsigned builds).
      if (kDebugMode) debugPrint('[RASP] Init skipped: $e');
    }
  }

  /// Force-terminate the app via SystemNavigator.
  /// Used only for highest-severity tamper events (repackaging, active hooking).
  static void _terminateApp() {
    try {
      SystemChannels.platform.invokeMethod<void>('SystemNavigator.pop');
    } catch (_) {}
  }
}
