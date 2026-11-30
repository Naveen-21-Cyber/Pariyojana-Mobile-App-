import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/velvet_colors.dart';
import '../../../../core/security/auth_service.dart';
import '../../../../shared_widgets/pariyojana_logo.dart';
import '../../../../core/profile/user_profile_provider.dart';
import '../../../../core/haptics/haptic_service.dart';
import '../../../../core/sounds/sound_service.dart';
import 'package:google_fonts/google_fonts.dart';

class PinLoginScreen extends ConsumerStatefulWidget {
  const PinLoginScreen({super.key});

  @override
  ConsumerState<PinLoginScreen> createState() => _PinLoginScreenState();
}

class _PinLoginScreenState extends ConsumerState<PinLoginScreen> {
  String _pinText = '';
  String _errorMessage = '';
  bool _isChecking = false;
  bool _hasAccountOnDevice = true;
  int _pinLength = 6; // loaded from storage

  // Brute-force lockout state
  int _failedAttempts = 0;
  static const int _maxAttempts = 5;
  static const Duration _lockoutDuration = Duration(minutes: 5);
  DateTime? _lockoutUntil;

  // Scrambled numpad — reshuffled on init and each wrong attempt
  List<String> _shuffledDigits = ['1','2','3','4','5','6','7','8','9','0'];

  void _reshuffleDigits() {
    setState(_reshuffleDigitsInPlace);
  }

  bool get _isLockedOut {
    if (_lockoutUntil == null) return false;
    return DateTime.now().isBefore(_lockoutUntil!);
  }

  String get _lockoutRemainingText {
    if (!_isLockedOut) return '';
    final remaining = _lockoutUntil!.difference(DateTime.now()).inSeconds + 1;
    return'Too many attempts. Try again in ${remaining}s';
  }

  @override
  void initState() {
    super.initState();
    final authNotifier = ref.read(authServiceProvider.notifier);
    _pinLength = authNotifier.cachedPinLength;
    _reshuffleDigitsInPlace();

    // Prompt biometrics on the first frame without waiting for audio or redundant storage reads.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final soundService = ref.read(soundServiceProvider);
      final storage = ref.read(secureStorageProvider);
      unawaited(soundService.stopMusic().catchError((_) {}));

      final cachedHasPin = authNotifier.cachedHasPin;
      if (cachedHasPin == true) {
        // Wait for GoRouter transition to settle before opening system BiometricPrompt,
        // preventing RealmeOS from dimming a mid-transition frame gray.
        Future.delayed(const Duration(milliseconds: 350), () {
          if (mounted) unawaited(_triggerBiometrics(silentFail: true));
        });
        return;
      }

      final results = await Future.wait<dynamic>([
        storage.hasPin(),
        storage.getPinLength(),
      ]);
      if (!mounted) return;
      final hasPin = results[0] as bool;
      final savedLength = results[1] as int;
      if (!hasPin) {
        setState(() {
          _hasAccountOnDevice = false;
          _errorMessage = 'ℹ No vault account found on this device. Please create your Master PIN first.';
        });
        return;
      }
      if (savedLength != _pinLength) {
        setState(() => _pinLength = savedLength);
      }
      await _triggerBiometrics(silentFail: true);
    });
  }

  void _reshuffleDigitsInPlace() {
    final rng = math.Random.secure();
    final digits = ['1', '2', '3', '4', '5', '6', '7', '8', '9', '0'];
    digits.shuffle(rng);
    _shuffledDigits = digits;
  }


  Future<void> _triggerBiometrics({bool silentFail = false}) async {
    if (!mounted || !_hasAccountOnDevice) return;
    final router = GoRouter.of(context);
    final auth = ref.read(authServiceProvider.notifier);
    final userProfileNotifier = ref.read(userProfileProvider.notifier);
    final haptics = ref.read(hapticServiceProvider);

    try {
      final success = await auth.authenticateBiometrics(forcePrompt: true);
      if (!mounted) return;
      if (success) {
        await userProfileNotifier.loadFromStorage();
        await haptics.successPattern();
        if (mounted) {
          router.go('/ideas');
        }
        return;
      }
    } catch (_) {}

    if (!silentFail && mounted) {
      setState(() {
        _errorMessage = 'Biometrics unavailable or canceled. Use PIN below.';
      });
      await haptics.warningPulse();
    }
  }

  Future<void> _onKeypadTap(String val) async {
    if (_isChecking || !mounted) return;
    final haptics = ref.read(hapticServiceProvider);

    // Block input during lockout — refresh the countdown display
    if (_isLockedOut) {
      setState(() {
        _errorMessage = _lockoutRemainingText;
      });
      return;
    }

    if (val == 'back') {
      if (_pinText.isNotEmpty) {
        setState(() {
          _pinText = _pinText.substring(0, _pinText.length - 1);
          _errorMessage = '';
        });
        await haptics.selectionClick();
      }
    } else {
      if (_pinText.length < _pinLength) {
        final newPin = _pinText + val;
        setState(() {
          _pinText = newPin;
          _errorMessage = '';
        });
        await haptics.selectionClick();

        // Auto-check only when exactly the expected PIN length is entered
        if (newPin.length == _pinLength) {
          unawaited(_verifyPinSubmission(newPin));
        }
      }
    }
  }

  Future<void> _verifyPinSubmission(String pin) async {
    if (!mounted) return;
    setState(() {
      _isChecking = true;
    });

    final router = GoRouter.of(context);
    final auth = ref.read(authServiceProvider.notifier);
    final userProfileNotifier = ref.read(userProfileProvider.notifier);
    final haptics = ref.read(hapticServiceProvider);

    final success = await auth.verifyPin(pin);
    if (!mounted) return;

    if (success) {
      _failedAttempts = 0;
      _lockoutUntil = null;
      await userProfileNotifier.loadFromStorage();
      await haptics.successPattern();
      if (mounted) {
        router.go('/ideas');
      }
    } else {
      await haptics.errorBuzz();
      if (!mounted) return;
      _failedAttempts++;

      String errorMsg;
      if (_failedAttempts >= _maxAttempts) {
        _lockoutUntil = DateTime.now().add(_lockoutDuration);
        _failedAttempts = 0; // reset counter after lockout starts
        errorMsg = _lockoutRemainingText;
        // Refresh the countdown every second during lockout
        unawaited(Future.doWhile(() async {
          await Future.delayed(const Duration(seconds: 1));
          if (!mounted) return false;
          if (!_isLockedOut) {
            if (mounted) setState(() { _errorMessage = ''; });
            return false;
          }
          if (mounted) setState(() { _errorMessage = _lockoutRemainingText; });
          return true;
        }));
      } else {
        final remaining = _maxAttempts - _failedAttempts;
        errorMsg = 'Incorrect PIN. $remaining attempt${remaining == 1 ?'' : 's'} left.';
      }

      setState(() {
        _isChecking = false;
        _errorMessage = errorMsg;
        _pinText = '';
      });
      _reshuffleDigits(); // scramble after wrong attempt
    }
  }


  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF000000) : VelvetColors.cream,
      extendBodyBehindAppBar: true,
      extendBody: true,
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          gradient: isDark
              ? null
              : const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    VelvetColors.cream,
                    Color(0xFFF6ECE1),
                    Color(0xFFFFF2EE),
                  ],
                ),
          color: isDark ? const Color(0xFF000000) : null,
        ),
        child: Padding(
          padding: MediaQuery.paddingOf(context),
          child: LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: IntrinsicHeight(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const SizedBox(height: 16),
                        const PariyojanaLogo(size: 82),
                        const SizedBox(height: 16),
                        Text(
                          'PARIYOJANA',
                          style: GoogleFonts.ubuntu(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: VelvetColors.textPrimary(context),
                            letterSpacing: 4.0,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Enter PIN to unlock your vault',
                          style: GoogleFonts.ubuntu(
                            fontSize: 13,
                            color: VelvetColors.textSecondary(context),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 28),

                        // Animated PIN Dot Row
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(
                            _pinLength,
                            (index) => AnimatedPinDot(isFilled: index < _pinText.length),
                          ),
                        ),
                        const SizedBox(height: 18),

                        // Error or Feedback Message
                        if (_errorMessage.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 24),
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
                        const SizedBox(height: 24),

                        // Scrambled PIN Keypad
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 44.0),
                          child: Column(
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                                children: [
                                  AnimatedKeypadButton(label: _shuffledDigits[0], onTap: () => _onKeypadTap(_shuffledDigits[0])),
                                  AnimatedKeypadButton(label: _shuffledDigits[1], onTap: () => _onKeypadTap(_shuffledDigits[1])),
                                  AnimatedKeypadButton(label: _shuffledDigits[2], onTap: () => _onKeypadTap(_shuffledDigits[2])),
                                ],
                              ),
                              const SizedBox(height: 14),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                                children: [
                                  AnimatedKeypadButton(label: _shuffledDigits[3], onTap: () => _onKeypadTap(_shuffledDigits[3])),
                                  AnimatedKeypadButton(label: _shuffledDigits[4], onTap: () => _onKeypadTap(_shuffledDigits[4])),
                                  AnimatedKeypadButton(label: _shuffledDigits[5], onTap: () => _onKeypadTap(_shuffledDigits[5])),
                                ],
                              ),
                              const SizedBox(height: 14),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                                children: [
                                  AnimatedKeypadButton(label: _shuffledDigits[6], onTap: () => _onKeypadTap(_shuffledDigits[6])),
                                  AnimatedKeypadButton(label: _shuffledDigits[7], onTap: () => _onKeypadTap(_shuffledDigits[7])),
                                  AnimatedKeypadButton(label: _shuffledDigits[8], onTap: () => _onKeypadTap(_shuffledDigits[8])),
                                ],
                              ),
                              const SizedBox(height: 14),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                                children: [
                                  FingerprintScannerWidget(onTap: () => _triggerBiometrics(silentFail: false)),
                                  AnimatedKeypadButton(label: _shuffledDigits[9], onTap: () => _onKeypadTap(_shuffledDigits[9])),
                                  AnimatedKeypadButton(
                                    label: 'back',
                                    onTap: () => _onKeypadTap('back'),
                                    icon: Icon(
                                      Icons.backspace_outlined,
                                      color: VelvetColors.iconColor(context),
                                      size: 22,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextButton(
                          onPressed: () => context.go('/pin_setup'),
                          child: Text(
                            _hasAccountOnDevice
                                ?'Change Vault Account / Reset PIN'
                                : 'Create Master PIN & Setup Vault',
                            style: GoogleFonts.ubuntu(
                              fontWeight: FontWeight.w600,
                              color: VelvetColors.coralPeach,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class AnimatedPinDot extends StatelessWidget {
  final bool isFilled;
  const AnimatedPinDot({super.key, required this.isFilled});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOutBack,
      margin: const EdgeInsets.symmetric(horizontal: 8),
      width: isFilled ? 18 : 14,
      height: isFilled ? 18 : 14,
      decoration: BoxDecoration(
        color: isFilled ? VelvetColors.coralPeach : Colors.transparent,
        shape: BoxShape.circle,
        border: Border.all(
          color: isFilled
              ? VelvetColors.coralPeach
              : VelvetColors.coralPeach.withValues(alpha: isDark ? 0.35 : 0.40),
          width: 2,
        ),
        boxShadow: isFilled
            ? [
                BoxShadow(
                  color: VelvetColors.coralPeach.withValues(alpha: 0.4),
                  blurRadius: 6,
                  spreadRadius: 1,
                )
              ]
            : [],
      ),
    );
  }
}

class AnimatedKeypadButton extends StatefulWidget {
  final String label;
  final VoidCallback onTap;
  final Widget? icon;

  const AnimatedKeypadButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
  });

  @override
  State<AnimatedKeypadButton> createState() => _AnimatedKeypadButtonState();
}

class _AnimatedKeypadButtonState extends State<AnimatedKeypadButton> {
  double _scale = 1.0;

  void _handleTap() {
    HapticFeedback.lightImpact();
    setState(() => _scale = 0.88);
    Future.delayed(const Duration(milliseconds: 100), () {
      if (mounted) {
        setState(() => _scale = 1.0);
      }
    });
    widget.onTap();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return AnimatedScale(
      scale: _scale,
      duration: const Duration(milliseconds: 100),
      curve: Curves.easeOut,
      child: Material(
        color: isDark ? const Color(0xFF000000) : Colors.white,
        shape: CircleBorder(
          side: BorderSide(
            color: VelvetColors.coralPeach.withValues(alpha: isDark ? 0.28 : 0.20),
            width: 1.2,
          ),
        ),
        child: InkWell(
          onTap: _handleTap,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: 68,
            height: 68,
            child: Center(
              child: widget.icon ??
                  Text(
                    widget.label,
                    style: TextStyle(
                      fontFamily: GoogleFonts.ubuntu().fontFamily,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: VelvetColors.textPrimary(context),
                    ),
                  ),
            ),
          ),
        ),
      ),
    );
  }
}

class FingerprintScannerWidget extends StatefulWidget {
  final VoidCallback onTap;
  const FingerprintScannerWidget({super.key, required this.onTap});

  @override
  State<FingerprintScannerWidget> createState() => _FingerprintScannerWidgetState();
}

class _FingerprintScannerWidgetState extends State<FingerprintScannerWidget> with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final scanValue = _controller.value;
        return Material(
          color: isDark ? const Color(0xFF000000) : Colors.white,
          shape: CircleBorder(
            side: BorderSide(
              color: VelvetColors.coralPeach.withValues(alpha: isDark ? 0.40 : 0.45),
              width: 1.2,
            ),
          ),
          child: InkWell(
            onTap: widget.onTap,
            customBorder: const CircleBorder(),
            child: SizedBox(
              width: 68,
              height: 68,
              child: ClipOval(
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: VelvetColors.coralPeach.withValues(alpha: 0.1 + 0.15 * scanValue),
                      ),
                    ),
                    const Icon(
                      Icons.fingerprint_rounded,
                      color: VelvetColors.coralPeach,
                      size: 30,
                    ),
                    Positioned(
                      top: 16 + (32 * scanValue),
                      left: 16,
                      right: 16,
                      child: Container(
                        height: 2.0,
                        decoration: BoxDecoration(
                          color: VelvetColors.coralPeach,
                          boxShadow: [
                            BoxShadow(
                              color: VelvetColors.coralPeach.withValues(alpha: 0.8),
                              blurRadius: 4,
                              spreadRadius: 1,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
