import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../core/backup/google_backup_service.dart';
import '../../../../core/security/auth_service.dart';
import '../../../../core/security/totp_service.dart';
import '../../../../core/theme/velvet_colors.dart';
import '../../../../shared_widgets/clay_card.dart';
import '../../../../shared_widgets/tab_tour.dart';
import '../../../../core/profile/user_profile_provider.dart';

class PinSetupScreen extends ConsumerStatefulWidget {
  const PinSetupScreen({super.key});

  @override
  ConsumerState<PinSetupScreen> createState() => _PinSetupScreenState();
}

class _PinSetupScreenState extends ConsumerState<PinSetupScreen> {
  final _usernameController = TextEditingController(text: 'Pariyojana User');
  final _bioController = TextEditingController(text: 'Full-Stack Developer & Security Researcher');
  final _pinController = TextEditingController();
  final _confirmPinController = TextEditingController();
  final _totpVerifyController = TextEditingController();

  int _selectedPinLength = 6;
  bool _enableBiometrics = true;
  bool _isGoogleAuthenticated = false;
  String? _googleEmail;
  String? _googlePhotoUrl;
  String _errorMessage = '';

  // Google Authenticator / Authy / Microsoft Authenticator 2FA
  bool _enableAuthenticator = false;
  String? _totpSecret;
  bool _isTotpVerified = false;
  bool _isTotpSecretVisible = false;

  @override
  void initState() {
    super.initState();
    // Fix GLogin duplication: if user already authenticated via Google on the
    // AppLaunchGatewayScreen, skip step 0 (sign-in slide) and jump straight
    // to step 1 (PIN setup) with their email/name pre-filled.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      try {
        final googleService = ref.read(googleBackupServiceProvider);
        final isSignedIn = await googleService.isUserSignedIn();
        if (isSignedIn && mounted) {
          final email = await googleService.getUserEmail();
          final photoUrl = await googleService.getUserPhotoUrl();
          if (email != null && email.isNotEmpty && mounted) {
            setState(() {
              _googleEmail = email;
              _googlePhotoUrl = photoUrl;
              _isGoogleAuthenticated = true;
              _usernameController.text = email.split('@').first;
            });
          }
        }
      } catch (_) {}
    });
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _bioController.dispose();
    _pinController.dispose();
    _confirmPinController.dispose();
    _totpVerifyController.dispose();
    super.dispose();
  }

  void _generateNewTotpSecret() {
    final secret = TotpService.generateSecret();
    setState(() {
      _totpSecret = secret;
      _isTotpVerified = false;
      _totpVerifyController.clear();
    });
  }

  bool _verifyEnteredTotp() {
    if (_totpSecret == null) return false;
    final code = _totpVerifyController.text.trim();
    final isValid = TotpService.verifyOtp(_totpSecret!, code);
    setState(() {
      _isTotpVerified = isValid;
    });
    return isValid;
  }

  Future<void> _onRegisterSubmit() async {
    setState(() {
      _errorMessage = '';
    });

    final username = _usernameController.text.trim();
    final pin = _pinController.text.trim();
    final confirm = _confirmPinController.text.trim();

    if (username.isEmpty || pin.isEmpty) {
      setState(() {
        _errorMessage = 'Username and Master PIN cannot be empty.';
      });
      return;
    }

    if (username.length > 24) {
      setState(() {
        _errorMessage = 'Username cannot exceed 24 characters.';
      });
      return;
    }

    if (pin.length != _selectedPinLength) {
      setState(() {
        _errorMessage = 'PIN must be exactly $_selectedPinLength numeric digits.';
      });
      return;
    }

    if (pin != confirm) {
      setState(() {
        _errorMessage = 'PIN and Confirmation PIN do not match.';
      });
      return;
    }

    // Validate TOTP if Authenticator is enabled
    if (_enableAuthenticator) {
      if (!_isTotpVerified) {
        final isValid = _verifyEnteredTotp();
        if (!isValid) {
          setState(() {
            _errorMessage = 'Invalid 6-digit Authenticator Code. Scan QR & enter current OTP.';
          });
          return;
        }
      }
    }

    final auth = ref.read(authServiceProvider.notifier);
    final userProfileNotifier = ref.read(userProfileProvider.notifier);
    final storage = ref.read(secureStorageProvider);
    final bio = _bioController.text.trim().isEmpty ? 'Tech Innovator & Project Builder' : _bioController.text.trim();

    // 1. SAVE EDITED USERNAME SYNCHRONOUSLY FIRST (Fixes Tour Tab username display bug)
    await userProfileNotifier.updateProfile(
      fullName: username,
      title: bio,
      avatarUrl: _googlePhotoUrl,
    );
    await storage.saveUsername(username);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('pariyojana_user_fullname', username);
      await prefs.setBool('pariyojana_show_welcome_on_mount', true);
      await prefs.setBool('pariyojana_app_blueprint_shown', false);
      await prefs.remove('pariyojana_last_seen_whats_new_version');
    } catch (_) {}

    // 2. Register user profile & setup encrypted Master PIN + optional TOTP 2FA
    final success = await auth.registerProfile(
      username: username,
      password: pin,
      totpSecret: _enableAuthenticator ? _totpSecret : null,
      enableBiometrics: _enableBiometrics,
    );
    if (!mounted) return;

    if (success) {
        await TabTour.resetAllTours();
        // GoRouter will automatically redirect /pin_setup → /ideas because
        // registerProfile() already sets AuthStatus.unlocked internally.
        return;
      }

    if (mounted) {
      setState(() {
        _errorMessage = 'Failed to register vault profile. Please try again.';
      });
    }
  }

  Widget _buildProfileSlide() {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 12),
        Text(
          _isGoogleAuthenticated
              ? 'Google Identity & Master PIN Setup'
              : 'Sovereign Master PIN Setup',
          style: TextStyle(
            fontSize: 21,
            fontWeight: FontWeight.bold,
            color: VelvetColors.textPrimary(context),
            letterSpacing: 1.0,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 4),
        Text(
          _isGoogleAuthenticated
              ? 'Signed in as $_googleEmail • Establish your local Master PIN'
              : 'Initialize your offline hardware-encrypted command center',
          style: TextStyle(
            fontSize: 11.5,
            color: _isGoogleAuthenticated
                ? (isDark ? const Color(0xFF4ADE80) : Colors.green.shade800)
                : VelvetColors.textSecondary(context),
            fontWeight: _isGoogleAuthenticated
                ? FontWeight.bold
                : FontWeight.normal,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 14),

        // HARDWARE SAFETY KEY EXPLANATION CARD
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF0F1E36) : const Color(0xFFEFF6FF),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isDark ? const Color(0xFF2563EB) : const Color(0xFF3B82F6).withValues(alpha: 0.4),
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF3B82F6).withValues(alpha: 0.08),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.shield_outlined, size: 16, color: Color(0xFF3B82F6)),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'WHY MASTER PIN IS REQUIRED',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.0,
                        color: isDark ? const Color(0xFF93C5FD) : const Color(0xFF1E40AF),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Your Master PIN derives the hardware encryption key inside Android KeyStore TEE — keeping local database tables 100% encrypted at rest.',
                style: TextStyle(
                  fontSize: 11,
                  color: isDark ? const Color(0xFFBFDBFE) : const Color(0xFF1E3A8A),
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        if (_errorMessage.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.redAccent.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.redAccent.withValues(alpha: 0.4)),
            ),
            child: Text(
              _errorMessage,
              style: const TextStyle(
                color: Colors.redAccent,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 10),
        ],

        ClayCard(
          color: VelvetColors.cardSurface(context),
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Username (Max 24 chars)',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: VelvetColors.textPrimary(context),
                      fontSize: 13,
                    ),
                  ),
                  Text(
                    '${_usernameController.text.length}/24',
                    style: TextStyle(
                      fontSize: 11,
                      color: VelvetColors.textSecondary(context),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _usernameController,
                maxLength: 24,
                inputFormatters: [
                  LengthLimitingTextInputFormatter(24),
                ],
                onChanged: (_) => setState(() {}),
                style: TextStyle(color: VelvetColors.textPrimary(context)),
                decoration: InputDecoration(
                  counterText: '',
                  hintText: 'Pariyojana User',
                  hintStyle: TextStyle(
                    color: VelvetColors.textSecondary(context).withValues(alpha: 0.5),
                  ),
                  filled: true,
                  fillColor: VelvetColors.surface(context),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: VelvetColors.border(context)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: VelvetColors.border(context)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(color: VelvetColors.coralPeach, width: 1.5),
                  ),
                ),
              ),
              const SizedBox(height: 14),

              Text(
                'Professional Bio / Title',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: VelvetColors.textPrimary(context),
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _bioController,
                maxLength: 64,
                inputFormatters: [
                  LengthLimitingTextInputFormatter(64),
                ],
                style: TextStyle(color: VelvetColors.textPrimary(context)),
                decoration: InputDecoration(
                  counterText: '',
                  hintText: 'e.g. Full-Stack Developer & Security Researcher',
                  hintStyle: TextStyle(
                    color: VelvetColors.textSecondary(context).withValues(alpha: 0.5),
                  ),
                  filled: true,
                  fillColor: VelvetColors.surface(context),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: VelvetColors.border(context)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: VelvetColors.border(context)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(color: VelvetColors.coralPeach, width: 1.5),
                  ),
                ),
              ),
              const SizedBox(height: 14),

              Row(
                children: [
                  const Icon(Icons.pin_rounded, size: 18, color: VelvetColors.coralPeach),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Master PIN Tier',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: VelvetColors.textPrimary(context),
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 8),
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8.0,
                runSpacing: 6.0,
                children: [
                  ...[
                    {'len': 6, 'label': '6 Digits (Standard)'},
                    {'len': 8, 'label': '8 Digits'},
                    {'len': 12, 'label': '12 Digits (High Security)'},
                  ].map((item) {
                    final len = item['len'] as int;
                    final label = item['label'] as String;
                    final isSel = _selectedPinLength == len;
                    return ChoiceChip(
                      label: Text(
                        label,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: isSel ? Colors.white : VelvetColors.textPrimary(context),
                        ),
                      ),
                      selected: isSel,
                      selectedColor: VelvetColors.coralPeach,
                      backgroundColor: VelvetColors.surface(context),
                      onSelected: (val) {
                        if (val) setState(() => _selectedPinLength = len);
                      },
                    );
                  }),
                ],
              ),
              const SizedBox(height: 14),

              Text(
                'Enter $_selectedPinLength-Digit Master PIN',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: VelvetColors.textPrimary(context),
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _pinController,
                obscureText: true,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(_selectedPinLength),
                ],
                style: TextStyle(
                  color: VelvetColors.textPrimary(context),
                  fontWeight: FontWeight.bold,
                  letterSpacing: 3.0,
                ),
                decoration: InputDecoration(
                  hintText: '•' * _selectedPinLength,
                  hintStyle: TextStyle(
                    color: VelvetColors.textSecondary(context).withValues(alpha: 0.5),
                    letterSpacing: 3.0,
                  ),
                  filled: true,
                  fillColor: VelvetColors.surface(context),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: VelvetColors.border(context)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: VelvetColors.border(context)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(color: VelvetColors.coralPeach, width: 1.5),
                  ),
                ),
              ),
              const SizedBox(height: 14),

              Text(
                'Confirm $_selectedPinLength-Digit Master PIN',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: VelvetColors.textPrimary(context),
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _confirmPinController,
                obscureText: true,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(_selectedPinLength),
                ],
                style: TextStyle(
                  color: VelvetColors.textPrimary(context),
                  fontWeight: FontWeight.bold,
                  letterSpacing: 3.0,
                ),
                decoration: InputDecoration(
                  hintText: '•' * _selectedPinLength,
                  hintStyle: TextStyle(
                    color: VelvetColors.textSecondary(context).withValues(alpha: 0.5),
                    letterSpacing: 3.0,
                  ),
                  filled: true,
                  fillColor: VelvetColors.surface(context),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: VelvetColors.border(context)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: VelvetColors.border(context)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(color: VelvetColors.coralPeach, width: 1.5),
                  ),
                ),
              ),
              const SizedBox(height: 14),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        const Icon(Icons.fingerprint_rounded, size: 18, color: VelvetColors.coralPeach),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Enable Biometrics (Finger / Face ID)',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: VelvetColors.textPrimary(context),
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Switch.adaptive(
                    value: _enableBiometrics,
                    activeThumbColor: VelvetColors.coralPeach,
                    onChanged: (val) {
                      setState(() => _enableBiometrics = val);
                    },
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // 2FA GOOGLE AUTHENTICATOR TOGGLE
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        const Icon(Icons.security_rounded, size: 18, color: Color(0xFF9333EA)),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Google Authenticator / Authy (2FA)',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: VelvetColors.textPrimary(context),
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Switch.adaptive(
                    value: _enableAuthenticator,
                    activeThumbColor: const Color(0xFF9333EA),
                    onChanged: (val) {
                      setState(() {
                        _enableAuthenticator = val;
                        if (val && _totpSecret == null) {
                          _generateNewTotpSecret();
                        }
                      });
                    },
                  ),
                ],
              ),

              // REAL SCANNABLE QR CODE & REAL 6-DIGIT VERIFICATION SETUP
              if (_enableAuthenticator && _totpSecret != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF201330) : const Color(0xFFF3E8FF),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: const Color(0xFF9333EA).withValues(alpha: 0.4),
                    ),
                  ),
                  child: Column(
                    children: [
                      Text(
                        'Scan QR in Google Authenticator or Authy',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: isDark ? const Color(0xFFD8B4FE) : const Color(0xFF581C87),
                        ),
                      ),
                      const SizedBox(height: 8),

                      // PRIVACY SHIELD NOTICE
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF2D1B44) : const Color(0xFFFAF5FF),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: const Color(0xFFC084FC).withValues(alpha: 0.4),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.shield_rounded, size: 14, color: Color(0xFFC084FC)),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                'Screenshots are disabled app-wide for security. Scan this QR code with a secondary device or copy the secret key below to paste directly into your Authenticator app.',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: isDark ? const Color(0xFFE9D5FF) : const Color(0xFF6B21A8),
                                  height: 1.3,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: const [
                            BoxShadow(color: Colors.black12, blurRadius: 6),
                          ],
                        ),
                        child: QrImageView(
                          data: 'otpauth://totp/Pariyojana:${_usernameController.text.trim().isEmpty ? 'User' : _usernameController.text.trim()}?secret=$_totpSecret&issuer=Pariyojana',
                          version: QrVersions.auto,
                          size: 150,
                          eyeStyle: const QrEyeStyle(
                            eyeShape: QrEyeShape.square,
                            color: Color(0xFF581C87),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF2D1B44) : Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: const Color(0xFF9333EA).withValues(alpha: 0.3),
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                _isTotpSecretVisible
                                    ? 'Secret: $_totpSecret'
                                    : 'Secret: ••••••••••••••••',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.bold,
                                  fontFamily: 'monospace',
                                  color: isDark ? const Color(0xFFE9D5FF) : const Color(0xFF6B21A8),
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            IconButton(
                              icon: Icon(
                                _isTotpSecretVisible
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility_outlined,
                                size: 16,
                                color: isDark ? const Color(0xFFD8B4FE) : const Color(0xFF6B21A8),
                              ),
                              onPressed: () {
                                setState(() {
                                  _isTotpSecretVisible = !_isTotpSecretVisible;
                                });
                              },
                              tooltip: 'Toggle Privacy Mask',
                            ),
                            IconButton(
                              icon: Icon(
                                Icons.copy_rounded,
                                size: 16,
                                color: isDark ? const Color(0xFFD8B4FE) : const Color(0xFF6B21A8),
                              ),
                              onPressed: () {
                                Clipboard.setData(ClipboardData(text: _totpSecret!));
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Secret copied! Clipboard will clear automatically in 30s for your privacy'),
                                    duration: Duration(seconds: 3),
                                  ),
                                );

                                // 30-Second Automatic Clipboard Clear
                                Future.delayed(const Duration(seconds: 30), () {
                                  Clipboard.setData(const ClipboardData(text: ''));
                                });
                              },
                              tooltip: 'Copy Base32 Secret',
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _totpVerifyController,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(6),
                        ],
                        onChanged: (_) => _verifyEnteredTotp(),
                        style: TextStyle(
                          color: isDark ? const Color(0xFFF3E8FF) : const Color(0xFF581C87),
                          fontWeight: FontWeight.bold,
                          letterSpacing: 3.0,
                        ),
                        textAlign: TextAlign.center,
                        decoration: InputDecoration(
                          hintText: 'Enter 6-Digit Code',
                          hintStyle: TextStyle(
                            color: (isDark ? const Color(0xFFC084FC) : const Color(0xFF581C87)).withValues(alpha: 0.5),
                            letterSpacing: 1.0,
                          ),
                          filled: true,
                          fillColor: isDark ? const Color(0xFF2D1B44) : Colors.white,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: Color(0xFF9333EA)),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: Color(0xFF9333EA)),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            _isTotpVerified
                                ? Icons.check_circle_rounded
                                : Icons.pending_outlined,
                            size: 14,
                            color: _isTotpVerified ? Colors.green : Colors.orange,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            _isTotpVerified
                                ? 'Authenticator 2FA Verified!'
                                : 'Enter current 6-digit OTP to verify',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.bold,
                              color: _isTotpVerified ? Colors.green : Colors.orange,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),

        const SizedBox(height: 24),
        Row(
          children: [
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: VelvetColors.textPrimary(context),
                side: BorderSide(color: VelvetColors.border(context)),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              ),
              onPressed: () {
                if (context.canPop()) {
                  context.pop();
                } else {
                  context.go('/gateway');
                }
              },
              child: const Text('Back'),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: VelvetColors.coralPeach,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                ),
                onPressed: _onRegisterSubmit,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    _isGoogleAuthenticated
                        ?'Lock Workspace & Initialize'
                        : 'Initialize Vault',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: VelvetColors.background(context),
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: isDark
                ? [
                    VelvetColors.background(context),
                    const Color(0xFF160E0E),
                    const Color(0xFF1E1313),
                  ]
                : [
                    VelvetColors.cream,
                    const Color(0xFFF6ECE1),
                    const Color(0xFFFFF2EE),
                  ],
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 20.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildProfileSlide(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
