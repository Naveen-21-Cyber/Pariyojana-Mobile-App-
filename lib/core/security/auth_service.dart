import 'dart:convert';
import 'dart:math';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';
import 'package:local_auth_android/local_auth_android.dart';
import 'package:local_auth_darwin/local_auth_darwin.dart';
import 'package:logger/logger.dart';
import 'package:pointycastle/digests/sha256.dart';
import 'secure_storage_service.dart';
import 'totp_service.dart';
import 'security_sanitizer.dart';
import '../../shared_widgets/tab_tour.dart';

final _log = Logger();


enum AuthStatus {
  onboarding,
  locked,
  unlocked,
}

class AuthService extends StateNotifier<AuthStatus> {
  final SecureStorageService _storage;
  final LocalAuthentication _localAuth;
  
  String? _decryptedDbKey;
  int _failedAttempts = 0;
  DateTime? _lockoutUntil;
  bool? _cachedHasPin;
  int? _cachedPinLength;
  bool? _cachedBiometricsEnabled;
  Future<void>? _pinStatusFuture;

  AuthService({
    required SecureStorageService storage,
    LocalAuthentication? localAuth,
  })  : _storage = storage,
        _localAuth = localAuth ?? LocalAuthentication(),
        super(AuthStatus.locked) {
    ForensicSecurityGuard.addLockListener(lockVault);
    _pinStatusFuture = checkPinStatus();
  }

  String? get decryptedDbKey => _decryptedDbKey;
  int get failedAttempts => _failedAttempts;
  bool? get cachedHasPin => _cachedHasPin;
  int get cachedPinLength => _cachedPinLength ?? 6;
  bool? get cachedBiometricsEnabled => _cachedBiometricsEnabled;
  Future<void> get pinStatusReady => _pinStatusFuture ?? Future.value();

  int get remainingLockoutSeconds {
    if (_lockoutUntil == null) return 0;
    final diff = _lockoutUntil!.difference(DateTime.now()).inSeconds;
    return diff > 0 ? diff : 0;
  }

  bool get isLockedOut => remainingLockoutSeconds > 0;

  Future<void> _recordFailedAttempt() async {
    _failedAttempts++;
    if (_failedAttempts >= 10) {
      _lockoutUntil = DateTime.now().add(const Duration(minutes: 5));
      _log.w('Security Alert: 10 consecutive failed PIN attempts — 5 minute lockout active');
    } else if (_failedAttempts >= 5) {
      _lockoutUntil = DateTime.now().add(const Duration(seconds: 30));
      _log.w('Security Alert: 5 consecutive failed PIN attempts — 30 second lockout active');
    }
    await Future.wait([
      _storage.savePinFailedAttempts(_failedAttempts),
      _storage.savePinLockoutUntilMs(_lockoutUntil?.millisecondsSinceEpoch),
    ]);
  }

  Future<void> _clearFailedAttempts() async {
    _failedAttempts = 0;
    _lockoutUntil = null;
    await Future.wait([
      _storage.savePinFailedAttempts(0),
      _storage.savePinLockoutUntilMs(null),
    ]);
  }

  void lockVault() {
    _decryptedDbKey = null;
    state = AuthStatus.locked;
  }

  Future<void> checkPinStatus() async {
    try {
      final results = await Future.wait<dynamic>([
        _storage.hasPin(),
        _storage.getPinLength(),
        _storage.isBiometricsEnabled(),
        _storage.getPinFailedAttempts(),
        _storage.getPinLockoutUntilMs(),
      ]);
      final hasPin = results[0] as bool;
      _cachedHasPin = hasPin;
      _cachedPinLength = results[1] as int;
      _cachedBiometricsEnabled = results[2] as bool;
      _failedAttempts = results[3] as int;
      final lockoutMs = results[4] as int?;
      _lockoutUntil = lockoutMs != null
          ? DateTime.fromMillisecondsSinceEpoch(lockoutMs)
          : null;
      if (!mounted) return;
      state = hasPin ? AuthStatus.locked : AuthStatus.onboarding;
    } catch (e) {
      if (mounted) state = AuthStatus.onboarding;
    }
  }

  Future<bool> setupPin(String pin, bool enableBiometrics) async {
    if (!ForensicSecurityGuard.isSecureSessionActive) {
      _log.e('setupPin rejected: ForensicSecurityGuard lock state engaged');
      return false;
    }
    try {
      final salt = _generateSalt();
      final hashedPin = _hashPinV2(pin, salt);
      await _storage.savePin(hashedPin, salt, pinLength: pin.length);
      await _storage.setBiometricsEnabled(enableBiometrics);
      
      await _clearFailedAttempts();
      _cachedHasPin = true;
      _cachedPinLength = pin.length;
      _cachedBiometricsEnabled = enableBiometrics;
      _decryptedDbKey = await _storage.getOrCreateDatabaseKey();
      state = AuthStatus.unlocked;
      return true;
    } catch (e, stack) {
      _log.e('setupPin failed', error: e, stackTrace: stack);
      return false;
    }
  }

  Future<bool> verifyPin(String pin) async {
    if (!ForensicSecurityGuard.isSecureSessionActive) {
      _log.e('verifyPin rejected: ForensicSecurityGuard lock state engaged');
      return false;
    }
    if (isLockedOut) {
      _log.w('verifyPin rejected: Brute-force lockout active ($remainingLockoutSeconds s remaining)');
      return false;
    }

    try {
      final storedHash = await _storage.getPinHash();
      final salt = await _storage.getPinSalt();
      if (storedHash == null || salt == null) {
        // If no PIN but there is a profile, fall back to checking password instead of PIN
        final hasProfile = await _storage.hasProfile();
        if (hasProfile) {
          final passwordOk = await verifyPassword(pin);
          if (passwordOk) {
            await _clearFailedAttempts();
            _decryptedDbKey = await _storage.getOrCreateDatabaseKey();
            state = AuthStatus.unlocked;
            return true;
          }
        }
        await _recordFailedAttempt();
        return false;
      }

      if (_verifyHash(pin, salt, storedHash)) {
        // Auto-upgrade legacy single-round SHA-256 PIN hash to stretched v2$ hash
        if (!storedHash.startsWith('v2\$')) {
          final upgraded = _hashPinV2(pin, salt);
          await _storage.savePin(upgraded, salt, pinLength: pin.length);
        }
        await _clearFailedAttempts();
        _decryptedDbKey = await _storage.getOrCreateDatabaseKey();
        state = AuthStatus.unlocked;
        return true;
      }
      await _recordFailedAttempt();
      return false;
    } catch (e) {
      await _recordFailedAttempt();
      return false;
    }
  }

  Future<bool> registerProfile({
    required String username,
    required String password,
    String? totpSecret,
    required bool enableBiometrics,
  }) async {
    try {
      final salt = _generateSalt();
      final hashedPassword = _hashPinV2(password, salt);
      await _storage.saveProfile(
        username: username,
        passwordHash: hashedPassword,
        passwordSalt: salt,
        totpSecret: totpSecret,
        mfaEnabled: totpSecret != null,
      );
      await _storage.savePin(hashedPassword, salt);
      await _storage.setBiometricsEnabled(enableBiometrics);
      await _clearFailedAttempts();
      
      _decryptedDbKey = await _storage.getOrCreateDatabaseKey();
      state = AuthStatus.unlocked;
      return true;
    } catch (e, stack) {
      _log.e('registerProfile failed', error: e, stackTrace: stack);
      return false;
    }
  }

  Future<bool> verifyPassword(String password) async {
    if (!ForensicSecurityGuard.isSecureSessionActive) {
      _log.e('verifyPassword rejected: ForensicSecurityGuard lock state engaged');
      return false;
    }
    if (isLockedOut) {
      _log.w('verifyPassword rejected: Brute-force lockout active ($remainingLockoutSeconds s remaining)');
      return false;
    }
    try {
      final storedHash = await _storage.getPasswordHash();
      final salt = await _storage.getPasswordSalt();
      if (storedHash == null || salt == null) return false;

      if (_verifyHash(password, salt, storedHash)) {
        await _clearFailedAttempts();
        return true;
      }
      await _recordFailedAttempt();
      return false;
    } catch (e) {
      await _recordFailedAttempt();
      return false;
    }
  }

  Future<bool> verifyTotp(String code) async {
    try {
      final isMfa = await _storage.isMfaEnabled();
      if (!isMfa) return true;
      
      final secret = await _storage.getTotpSecret();
      if (secret == null) return false;

      return TotpService.verifyOtp(secret, code);
    } catch (e) {
      return false;
    }
  }

  Future<bool> loginWithPasswordAndMfa(String password, String totpCode) async {
    final passwordOk = await verifyPassword(password);
    if (!passwordOk) return false;

    final totpOk = await verifyTotp(totpCode);
    if (!totpOk) return false;

    _decryptedDbKey = await _storage.getOrCreateDatabaseKey();
    state = AuthStatus.unlocked;
    return true;
  }

  Future<bool> authenticateBiometrics({bool forcePrompt = false}) async {
    try {
      if (!ForensicSecurityGuard.isSecureSessionActive) {
        _log.e('Biometric unlock rejected: ForensicSecurityGuard lock state engaged');
        return false;
      }
      if (isLockedOut) {
        _log.w('Biometric unlock rejected: Brute-force lockout active ($remainingLockoutSeconds s)');
        return false;
      }

      // OWASP Top 10 A01 (Broken Access Control): Biometrics MUST NEVER unlock
      // if no PIN / account has been provisioned on this device.
      final hasAccountFuture = _cachedHasPin != null
          ? Future<bool>.value(_cachedHasPin!)
          : Future.wait([_storage.hasPin(), _storage.hasProfile()])
              .then((r) => r[0] || r[1]);
      final enabledFuture = forcePrompt
          ? Future<bool>.value(true)
          : (_cachedBiometricsEnabled != null
              ? Future<bool>.value(_cachedBiometricsEnabled!)
              : _storage.isBiometricsEnabled());

      final checks = await Future.wait<bool>([
        hasAccountFuture,
        enabledFuture,
        _localAuth.canCheckBiometrics,
        _localAuth.isDeviceSupported(),
      ]);

      final hasAccount = checks[0];
      _cachedHasPin = hasAccount;
      if (!hasAccount) {
        _log.w('Biometric unlock rejected: No account/PIN provisioned on this device');
        return false;
      }

      if (!checks[1]) return false;

      if (!checks[2] && !checks[3]) {
        _log.w('Biometrics / Device Auth not supported on hardware');
        return false;
      }

      final didAuthenticate = await _localAuth.authenticate(
        localizedReason: 'Unlock Pariyojana Workspace using Fingerprint',
        authMessages: const <AuthMessages>[
          AndroidAuthMessages(
            signInTitle: 'Pariyojana Secured Unlock',
            biometricHint: 'Authenticate using Fingerprint',
            cancelButton: 'Cancel',
          ),
          IOSAuthMessages(
            cancelButton: 'Cancel',
            goToSettingsButton: 'Settings',
            goToSettingsDescription: 'Please enable Biometrics in your device settings.',
            lockOut: 'Biometrics locked out. Please re-enable.',
          ),
        ],
        options: const AuthenticationOptions(
          biometricOnly: false,
          stickyAuth: true,
          useErrorDialogs: true,
        ),
      );

      if (didAuthenticate) {
        await _clearFailedAttempts();
        _decryptedDbKey = await _storage.getOrCreateDatabaseKey();
        state = AuthStatus.unlocked;
        return true;
      }
      return false;
    } on PlatformException {
      return false;
    } catch (e) {
      return false;
    }
  }


  void lock() {
    _decryptedDbKey = null;
    state = AuthStatus.locked;
  }

  /// Full logout: wipes all local credentials (PIN, profile, DB key) and resets
  /// the app to the onboarding state. Use for "Sign Out" / "Reset Account".
  Future<void> logout() async {
    _decryptedDbKey = null;
    _cachedHasPin = false;
    _cachedBiometricsEnabled = false;
    try {
      await _storage.clearAll();
    } catch (_) {}
    try {
      await TabTour.resetAllTours();
    } catch (_) {}
    state = AuthStatus.onboarding;
  }

  @override
  void dispose() {
    ForensicSecurityGuard.removeLockListener(lockVault);
    super.dispose();
  }

  String _generateSalt() {
    // Always use cryptographically secure random. Random.secure() is guaranteed
    // available on all Android/iOS devices. If it ever fails, we must NOT silently
    // fall back to an insecure source — throw so the caller can surface the error.
    final random = Random.secure();
    final bytes = Uint8List.fromList(List<int>.generate(16, (_) => random.nextInt(256)));
    return bytes.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
  }

  String _hashPinV1(String pin, String salt) {
    final digest = SHA256Digest();
    final combined = Uint8List.fromList(utf8.encode(pin + salt));
    final hashed = digest.process(combined);
    return hashed.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
  }

  /// Stretched 20,000-round iterated SHA-256 key derivation (`v2$` prefix).
  String _hashPinV2(String pin, String salt) {
    final digest = SHA256Digest();
    final saltBytes = utf8.encode(salt);
    Uint8List current = digest.process(Uint8List.fromList(utf8.encode('$salt:$pin')));
    for (int i = 0; i < 20000; i++) {
      final input = Uint8List(current.length + saltBytes.length);
      input.setAll(0, current);
      input.setAll(current.length, saltBytes);
      current = digest.process(input);
    }
    final hex = current.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
    return 'v2\$$hex';
  }

  bool _verifyHash(String secret, String salt, String storedHash) {
    final candidate = storedHash.startsWith('v2\$')
        ? _hashPinV2(secret, salt)
        : _hashPinV1(secret, salt);
    return SecuritySanitizer.constantTimeEquals(storedHash, candidate);
  }
}

final secureStorageProvider = Provider<SecureStorageService>((ref) {
  return SecureStorageService();
});

final authServiceProvider = StateNotifierProvider<AuthService, AuthStatus>((ref) {
  final storage = ref.watch(secureStorageProvider);
  return AuthService(storage: storage);
});

final decryptedDbKeyProvider = Provider<String?>((ref) {
  final authService = ref.watch(authServiceProvider.notifier);
  ref.watch(authServiceProvider);
  if (!ForensicSecurityGuard.isSecureSessionActive) {
    return null;
  }
  return authService.decryptedDbKey;
});
