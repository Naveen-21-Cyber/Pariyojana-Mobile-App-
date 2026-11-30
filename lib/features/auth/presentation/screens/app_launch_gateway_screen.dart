import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../core/theme/velvet_colors.dart';
import '../../../../core/haptics/haptic_service.dart';
import '../../../../core/backup/google_backup_service.dart';
import '../../../../core/profile/user_profile_provider.dart';
import '../../../../shared_widgets/glass_snackbar.dart';
import '../../../../shared_widgets/professional_icon.dart';

/// App Launch Gateway Consultation Screen
/// Inspired by welcome guide.jpg — offers users the sovereign choice
/// between Google Drive zero-knowledge cloud sync or pure offline Master PIN.
class AppLaunchGatewayScreen extends ConsumerStatefulWidget {
  const AppLaunchGatewayScreen({super.key});

  @override
  ConsumerState<AppLaunchGatewayScreen> createState() => _AppLaunchGatewayScreenState();
}

class _AppLaunchGatewayScreenState extends ConsumerState<AppLaunchGatewayScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _floatCtrl;
  bool _isSigningIn = false;

  @override
  void initState() {
    super.initState();
    _floatCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3200),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _floatCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleGoogleSignIn() async {
    final haptic = ref.read(hapticServiceProvider);
    unawaited(haptic.mediumImpact());

    setState(() => _isSigningIn = true);
    try {
      final googleBackupService = ref.read(googleBackupServiceProvider);
      final success = await googleBackupService.signIn();

      if (!mounted) return;

      if (success) {
        // Sync user photo & profile
        await ref.read(userProfileProvider.notifier).syncGooglePhoto();
        await haptic.successPattern();

        // Mark onboarding complete so router never redirects back to legacy onboarding
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool('velvet_onboarding_complete', true);

        // Proceed to master PIN setup to finalize vault encryption key
        if (mounted) {
          GlassSnackBar.show(
            context,
            'Google account connected! Now establish your local encryption PIN.',
          );
          context.go('/pin_setup');
        }
      } else {
        await haptic.warningPulse();
        if (mounted) {
          GlassSnackBar.show(
            context,
            'Google Sign-In was cancelled or failed. You can continue with Master PIN below.',
          );
        }
      }
    } catch (e) {
      if (mounted) {
        GlassSnackBar.show(
          context,
          'Google Sign-In cancelled or unavailable. You can continue with Master PIN.',
        );
      }
    } finally {
      if (mounted) setState(() => _isSigningIn = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final haptic = ref.read(hapticServiceProvider);

    return Scaffold(
      backgroundColor: isDark ? VelvetColors.darkBg : VelvetColors.cream,
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const SizedBox(height: 20),

              // 1. Header Brand Typography: 'pariyojana' with strictly light/peach orange lerp
              AnimatedBuilder(
                animation: _floatCtrl,
                builder: (context, _) {
                  const lightOrange = Color(0xFFFFB074);
                  const peachOrange = Color(0xFFFF7A45);
                  final blendedColor = Color.lerp(lightOrange, peachOrange, _floatCtrl.value)!;
                  return Text(
                    'pariyojana',
                    style: GoogleFonts.ubuntu(
                      fontSize: 34,
                      fontWeight: FontWeight.w900,
                      color: blendedColor,
                      letterSpacing: -1.0,
                    ),
                  );
                },
              ),

              const SizedBox(height: 14),

              // 2. Whimsical Floating Characters Banner (matching welcome guide.jpg)
              SizedBox(
                height: 80,
                child: AnimatedBuilder(
                  animation: _floatCtrl,
                  builder: (context, child) {
                    final val = _floatCtrl.value;
                    return Stack(
                      alignment: Alignment.center,
                      clipBehavior: Clip.none,
                      children: [
                        // Left: Saturn-like Green Sphere with Yellow Rings
                        Positioned(
                          left: 16,
                          top: 8 + math.sin(val * 2 * math.pi) * 4,
                          child: _buildWhimsicalSaturn(),
                        ),
                        // Coral Pink Peeking Character
                        Positioned(
                          left: 88,
                          top: 18 + math.sin((val + 0.3) * 2 * math.pi) * 3.5,
                          child: _buildWhimsicalCoral(),
                        ),
                        // Center: Hello~ Speech Bubble
                        Positioned(
                          top: 4 + math.sin((val + 0.6) * 2 * math.pi) * 3,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: const Color(0xFFE2E8F0), width: 1.5),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.08),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Text(
                              'Hello~ ',
                              style: GoogleFonts.ubuntu(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: const Color(0xFF1E293B),
                              ),
                            ),
                          ),
                        ),
                        // Golden Yellow Character with Spectacles
                        Positioned(
                          right: 88,
                          top: 14 + math.sin((val + 0.5) * 2 * math.pi) * 4,
                          child: _buildWhimsicalYellowWithGlasses(),
                        ),
                        // Right: Sky Blue Character
                        Positioned(
                          right: 16,
                          top: 10 + math.sin((val + 0.8) * 2 * math.pi) * 3.5,
                          child: _buildWhimsicalBlue(),
                        ),
                      ],
                    );
                  },
                ),
              ),

              const SizedBox(height: 20),

              // 3. Main Prompt
              Text(
                'Welcome to Pariyojana',
                style: GoogleFonts.ubuntu(
                  fontSize: 25,
                  fontWeight: FontWeight.w900,
                  color: isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A),
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'परियोजना • "Your Private Workspace for Ideas, Research & Careers"',
                textAlign: TextAlign.center,
                style: GoogleFonts.ubuntu(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: VelvetColors.coralPeach,
                ),
              ),
              const SizedBox(height: 16),

              // Pariyojana Architecture & Sovereign Explanation Card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF161E2E).withValues(alpha: 0.85)
                      : Colors.white.withValues(alpha: 0.9),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                    color: VelvetColors.coralPeach.withValues(alpha: 0.35),
                    width: 1.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: VelvetColors.coralPeach.withValues(alpha: 0.08),
                      blurRadius: 18,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                          decoration: BoxDecoration(
                            color: VelvetColors.coralPeach.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'SOVEREIGN OFFLINE ARCHITECTURE',
                            style: GoogleFonts.ubuntu(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w900,
                              color: VelvetColors.coralPeach,
                              letterSpacing: 0.7,
                            ),
                          ),
                        ),
                        const Spacer(),
                        const Icon(Icons.shield_outlined, size: 16, color: Color(0xFF10B981)),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Engineered for builders, researchers, and developers who demand 100% privacy and local encryption over their thoughts, code, and career.',
                      style: GoogleFonts.ubuntu(
                        fontSize: 11.5,
                        color: isDark ? Colors.white70 : const Color(0xFF475569),
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        _buildFeaturePill(context, icon: 'IDEA', title: 'Idea Vault', desc: 'Private encrypted notes', isDark: isDark),
                        const SizedBox(width: 8),
                        _buildFeaturePill(context, icon: 'GO', title: 'Projects', desc: 'Sprints & GitHub sync', isDark: isDark),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        _buildFeaturePill(context, icon: 'LAB', title: 'Research', desc: 'Paper summaries & QA', isDark: isDark),
                        const SizedBox(width: 8),
                        _buildFeaturePill(context, icon: 'JOB', title: 'Jobs & Sprints', desc: 'Dossiers & LPA tools', isDark: isDark),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              Text(
                'Sign in to get started',
                style: GoogleFonts.ubuntu(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Choose how you want to initialize your vault storage.',
                textAlign: TextAlign.center,
                style: GoogleFonts.ubuntu(
                  fontSize: 12.5,
                  color: VelvetColors.textSecondary(context),
                ),
              ),

              const SizedBox(height: 20),

              // 4. Action Option 1: Continue with Google (matched to Sovereign PIN card)
              Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  gradient: isDark
                      ? const LinearGradient(
                          colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        )
                      : null,
                  color: isDark ? null : Colors.white,
                  border: Border.all(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.14)
                        : const Color(0xFFE2E8F0),
                    width: 1.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: isDark
                          ? const Color(0xFF0F172A).withValues(alpha: 0.35)
                          : const Color(0xFFE2E8F0),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Material(
                  color: Colors.transparent,
                  borderRadius: BorderRadius.circular(22),
                  child: InkWell(
                    onTap: _isSigningIn ? null : _handleGoogleSignIn,
                    borderRadius: BorderRadius.circular(22),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: isDark
                                  ? Colors.white.withValues(alpha: 0.12)
                                  : const Color(0xFFF1F5F9),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: isDark
                                    ? Colors.white.withValues(alpha: 0.22)
                                    : const Color(0xFFE2E8F0),
                                width: 1.5,
                              ),
                            ),
                            child: Center(
                              child: _isSigningIn
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(strokeWidth: 2),
                                    )
                                  : _buildGoogleGLogo(),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Sign in with Google',
                                  style: GoogleFonts.ubuntu(
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                    color: isDark ? Colors.white : const Color(0xFF1E293B),
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  'Encrypted backups to private Drive AppData',
                                  style: GoogleFonts.ubuntu(
                                    fontSize: 11.5,
                                    color: isDark
                                        ? const Color(0xFF94A3B8)
                                        : VelvetColors.textSecondary(context),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            Icons.arrow_forward_ios_rounded,
                            size: 14,
                            color: isDark ? Colors.white60 : const Color(0xFF94A3B8),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // 5. Action Option 2: Set up Sovereign Master PIN (100% Offline)
              Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  gradient: const LinearGradient(
                    colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF0F172A).withValues(alpha: 0.3),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () async {
                      unawaited(haptic.mediumImpact());
                      final prefs = await SharedPreferences.getInstance();
                      await prefs.setBool('velvet_onboarding_complete', true);
                      if (context.mounted) {
                        context.go('/pin_setup');
                      }
                    },
                    borderRadius: BorderRadius.circular(22),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: VelvetColors.coralPeach.withValues(alpha: 0.2),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: VelvetColors.coralPeach.withValues(alpha: 0.5),
                                width: 1.5,
                              ),
                            ),
                            child: const Center(
                              child: Icon(
                                Icons.shield_rounded,
                                color: VelvetColors.coralPeach,
                                size: 22,
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Set up Sovereign Master PIN',
                                  style: GoogleFonts.ubuntu(
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  '100% offline • Encrypted on your device',
                                  style: GoogleFonts.ubuntu(
                                    fontSize: 11.5,
                                    color: const Color(0xFF94A3B8),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.arrow_forward_ios_rounded,
                            size: 14,
                            color: Colors.white60,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 28),

              // 6. Existing user prompt
              TextButton(
                onPressed: () {
                  haptic.lightTap();
                  context.go('/pin_login');
                },
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                ),
                child: RichText(
                  text: TextSpan(
                    text: 'Already created a vault? ',
                    style: GoogleFonts.ubuntu(
                      fontSize: 13,
                      color: VelvetColors.textSecondary(context),
                    ),
                    children: [
                      TextSpan(
                        text: 'Unlock with PIN',
                        style: GoogleFonts.ubuntu(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: VelvetColors.coralPeach,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 20),

              // 7. Security Guarantee Pill
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: VelvetColors.mint.withValues(alpha: isDark ? 0.12 : 0.08),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: VelvetColors.mint.withValues(alpha: 0.3),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.lock_rounded, size: 14, color: VelvetColors.mint),
                    const SizedBox(width: 8),
                    Text(
                      '100% Private • No Tracking',
                      style: GoogleFonts.ubuntu(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: isDark ? const Color(0xFFA7F3D0) : const Color(0xFF047857),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFeaturePill(
    BuildContext context, {
    required String icon,
    required String title,
    required String desc,
    required bool isDark,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF0F172A).withValues(alpha: 0.6) : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isDark ? Colors.white10 : const Color(0xFFE2E8F0),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ProfessionalIcon(
              icon,
              size: 17,
              color: VelvetColors.coralPeach,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.ubuntu(
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white : const Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    desc,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.ubuntu(
                      fontSize: 9.5,
                      color: VelvetColors.textSecondary(context),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGoogleGLogo() {
    return SizedBox(
      width: 22,
      height: 22,
      child: CustomPaint(
        painter: _GoogleGLogoPainter(),
      ),
    );
  }

  Widget _buildWhimsicalSaturn() {
    return SizedBox(
      width: 50,
      height: 50,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Transform.rotate(
            angle: -0.35,
            child: Container(
              width: 48,
              height: 16,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFFFACC15), width: 3),
              ),
            ),
          ),
          Container(
            width: 32,
            height: 32,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Color(0xFF4ADE80),
            ),
            child: Center(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(width: 3, height: 3, decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF1E293B))),
                  const SizedBox(width: 6),
                  Container(width: 3, height: 3, decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF1E293B))),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWhimsicalCoral() {
    return Container(
      width: 34,
      height: 34,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        color: Color(0xFFFB7185),
      ),
      child: Center(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(width: 3, height: 3, decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white)),
            const SizedBox(width: 5),
            Container(width: 3, height: 3, decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white)),
          ],
        ),
      ),
    );
  }

  Widget _buildWhimsicalYellowWithGlasses() {
    return Container(
      width: 36,
      height: 36,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        color: Color(0xFFFBBF24),
      ),
      child: Center(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFF1E293B), width: 1.5),
              ),
            ),
            Container(width: 2, height: 1.5, color: const Color(0xFF1E293B)),
            Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFF1E293B), width: 1.5),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWhimsicalBlue() {
    return Container(
      width: 34,
      height: 34,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        color: Color(0xFF38BDF8),
      ),
      child: Center(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(width: 3, height: 3, decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white)),
            const SizedBox(width: 5),
            Container(width: 3, height: 3, decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white)),
          ],
        ),
      ),
    );
  }
}

/// Official multi-color Google 'G' logo vector painter with authentic Skia paths
class _GoogleGLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 48.0;

    // 1. Red Section (Top arc)
    final pRed = Path()
      ..moveTo(24 * s, 9.5 * s)
      ..cubicTo((24 + 3.54) * s, 9.5 * s, (24 + 6.71) * s, (9.5 + 1.22) * s, 33.21 * s, 13.1 * s)
      ..lineTo(40.06 * s, 6.25 * s)
      ..cubicTo(35.9 * s, 2.38 * s, 30.47 * s, 0 * s, 24 * s, 0 * s)
      ..cubicTo(14.62 * s, 0 * s, 6.51 * s, 5.38 * s, 2.56 * s, 13.22 * s)
      ..lineTo(10.54 * s, 19.41 * s)
      ..cubicTo(12.43 * s, 13.72 * s, 17.74 * s, 9.5 * s, 24 * s, 9.5 * s)
      ..close();
    canvas.drawPath(pRed, Paint()..color = const Color(0xFFEA4335)..style = PaintingStyle.fill);

    // 2. Blue Section (Right bar + top curve)
    final pBlue = Path()
      ..moveTo(46.98 * s, 24.55 * s)
      ..cubicTo(46.98 * s, (24.55 - 1.57) * s, (46.98 - 0.15) * s, (24.55 - 3.09) * s, 46.6 * s, 20.0 * s)
      ..lineTo(24 * s, 20.0 * s)
      ..lineTo(24 * s, 29.02 * s)
      ..lineTo(36.94 * s, 29.02 * s)
      ..cubicTo((36.94 - 0.58) * s, (29.02 + 2.96) * s, (36.94 - 2.26) * s, (29.02 + 5.48) * s, 32.16 * s, 36.2 * s)
      ..lineTo(39.89 * s, 42.2 * s)
      ..cubicTo(44.4 * s, 38.02 * s, 46.98 * s, 31.84 * s, 46.98 * s, 24.55 * s)
      ..close();
    canvas.drawPath(pBlue, Paint()..color = const Color(0xFF4285F4)..style = PaintingStyle.fill);

    // 3. Yellow Section (Left curve)
    final pYellow = Path()
      ..moveTo(10.53 * s, 28.59 * s)
      ..cubicTo((10.53 - 0.48) * s, (28.59 - 1.45) * s, 9.77 * s, (28.59 - 2.99) * s, 9.77 * s, 24 * s)
      ..cubicTo(9.77 * s, (24 - 1.55) * s, 10.05 * s, (24 - 3.14) * s, 10.53 * s, 19.41 * s)
      ..lineTo(2.56 * s, 13.22 * s)
      ..cubicTo(0.92 * s, 16.46 * s, 0 * s, 20.12 * s, 0 * s, 24 * s)
      ..cubicTo(0 * s, 27.88 * s, 0.92 * s, 31.54 * s, 2.56 * s, 34.78 * s)
      ..lineTo(10.53 * s, 28.59 * s)
      ..close();
    canvas.drawPath(pYellow, Paint()..color = const Color(0xFFFBBC05)..style = PaintingStyle.fill);

    // 4. Green Section (Bottom curve)
    final pGreen = Path()
      ..moveTo(24 * s, 48 * s)
      ..cubicTo((24 + 6.48) * s, 48 * s, (24 + 11.93) * s, (48 - 2.13) * s, 39.89 * s, 42.19 * s)
      ..lineTo(32.16 * s, 36.19 * s)
      ..cubicTo((32.16 - 2.15) * s, (36.19 + 1.45) * s, (32.16 - 4.92) * s, 38.49 * s, 24 * s, 38.49 * s)
      ..cubicTo((24 - 6.26) * s, 38.49 * s, 12.43 * s, (38.49 - 4.22) * s, 10.53 * s, 28.59 * s)
      ..lineTo(2.56 * s, 34.78 * s)
      ..cubicTo(6.51 * s, 42.62 * s, 14.62 * s, 48 * s, 24 * s, 48 * s)
      ..close();
    canvas.drawPath(pGreen, Paint()..color = const Color(0xFF34A853)..style = PaintingStyle.fill);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
