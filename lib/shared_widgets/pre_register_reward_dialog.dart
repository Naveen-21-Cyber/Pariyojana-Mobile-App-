import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../core/rewards/pre_register_reward_service.dart';
import 'app_lottie.dart';
import 'professional_icon.dart';

// ---------------------------------------------------------------------------
// Pre-Registration Founding Pioneer Reward Dialog
// ---------------------------------------------------------------------------

class PreRegisterRewardDialog extends ConsumerStatefulWidget {
  const PreRegisterRewardDialog({super.key});

  /// Show the dialog on startup if the user is eligible and hasn't claimed yet.
  /// The prompt is only shown once per install to avoid being annoying.
  static Future<void> showIfNeeded(BuildContext context, WidgetRef ref) async {
    try {
      // Only show inside the eligibility window.
      if (!PreRegisterRewardService.isWindowOpen) return;

      final claimed = await PreRegisterRewardService.isClaimed();
      if (claimed) return;

      final shown = await PreRegisterRewardService.wasPromptShown();
      if (shown) return;

      await PreRegisterRewardService.markPromptShown();

      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        barrierColor: Colors.black87,
        builder: (_) => const PreRegisterRewardDialog(),
      );
    } catch (_) {}
  }

  /// Manually re-show (e.g. from Settings).
  static Future<void> showManual(BuildContext context) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierColor: Colors.black87,
      builder: (_) => const PreRegisterRewardDialog(),
    );
  }

  @override
  ConsumerState<PreRegisterRewardDialog> createState() =>
      _PreRegisterRewardDialogState();
}

class _PreRegisterRewardDialogState
    extends ConsumerState<PreRegisterRewardDialog>
    with TickerProviderStateMixin {
  late final AnimationController _shimmerCtrl;
  late final AnimationController _starCtrl;
  late final AnimationController _entryCtrl;
  late final Animation<double> _scaleAnim;
  late final Animation<double> _fadeAnim;

  bool _isClaiming = false;
  bool _isClaimed  = false;
  bool _alreadyClaimed = false;

  static const _gold   = Color(0xFFFFD700);
  static const _gold2  = Color(0xFFFFC400);
  static const _amber  = Color(0xFFFFB74D);
  static const _dark   = Color(0xFF0D0A06);
  static const _obsidian = Color(0xFF1A1208);

  static const _perks = [
    _PerkData(
      icon: 'STAR',
      title: 'Day-One Pioneer Badge',
      subtitle: 'Gold shimmer badge shown in your Executive Profile',
    ),
    _PerkData(
      icon: '30D',
      title: 'Founding Sovereign Status',
      subtitle: 'Exclusive golden UI accents throughout the app',
    ),
    _PerkData(
      icon: 'SEC',
      title: 'Cryptographic Pioneer Certificate',
      subtitle: 'Signed with your device hardware fingerprint',
    ),
    _PerkData(
      icon: 'FAST',
      title: '"Genesis Dawn" 432Hz Soundscape',
      subtitle: 'Exclusive focus track in the Vadya deck',
    ),
  ];

  @override
  void initState() {
    super.initState();

    _shimmerCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat();

    _starCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4000),
    )..repeat();

    _entryCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );

    _scaleAnim = CurvedAnimation(
      parent: _entryCtrl,
      curve: Curves.elasticOut,
    );

    _fadeAnim = CurvedAnimation(
      parent: _entryCtrl,
      curve: Curves.easeIn,
    );

    _entryCtrl.forward();
    _checkAlreadyClaimed();
  }

  Future<void> _checkAlreadyClaimed() async {
    final claimed = await PreRegisterRewardService.isClaimed();
    if (mounted && claimed) {
      setState(() => _alreadyClaimed = true);
    }
  }

  @override
  void dispose() {
    _shimmerCtrl.dispose();
    _starCtrl.dispose();
    _entryCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleClaim() async {
    if (_isClaiming || _isClaimed || _alreadyClaimed) return;

    setState(() => _isClaiming = true);

    await HapticFeedback.heavyImpact();

    final success = await PreRegisterRewardService.claimReward();

    if (!mounted) return;

    if (success) {
      await HapticFeedback.heavyImpact();
      await Future<void>.delayed(const Duration(milliseconds: 120));
      await HapticFeedback.heavyImpact();
      setState(() {
        _isClaiming = false;
        _isClaimed  = true;
      });
    } else {
      setState(() => _isClaiming = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return FadeTransition(
      opacity: _fadeAnim,
      child: ScaleTransition(
        scale: _scaleAnim,
        child: Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 40),
          child: _buildCard(isDark),
        ),
      ),
    );
  }

  Widget _buildCard(bool isDark) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(32),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_obsidian, Color(0xFF2B1F06), _dark],
        ),
        border: Border.all(color: _gold.withValues(alpha: 0.35), width: 1.4),
        boxShadow: [
          BoxShadow(
            color: _gold.withValues(alpha: 0.25),
            blurRadius: 60,
            spreadRadius: 4,
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.7),
            blurRadius: 30,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(32),
        child: Stack(
          children: [
            // Background star particles
            Positioned.fill(child: _buildStarField()),
            // Shimmer top beam
            _buildTopBeam(),
            // Content
            SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 36, 24, 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildCrown(),
                  const SizedBox(height: 18),
                  _buildTitle(),
                  const SizedBox(height: 8),
                  _buildSubtitle(),
                  const SizedBox(height: 26),
                  _buildCutoffBadge(),
                  const SizedBox(height: 22),
                  ..._perks.map((p) => _buildPerkRow(p)),
                  const SizedBox(height: 26),
                  _buildClaimButton(),
                  const SizedBox(height: 12),
                  _buildDismissButton(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBeam() {
    return AnimatedBuilder(
      animation: _shimmerCtrl,
      builder: (_, __) {
        final t = _shimmerCtrl.value;
        return Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: 3,
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Colors.transparent,
                  _gold2.withValues(alpha: 0.9),
                  Colors.transparent,
                ],
                stops: [
                  (t - 0.4).clamp(0.0, 1.0),
                  t.clamp(0.0, 1.0),
                  (t + 0.4).clamp(0.0, 1.0),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildStarField() {
    return AnimatedBuilder(
      animation: _starCtrl,
      builder: (_, __) {
        return CustomPaint(
          painter: _StarFieldPainter(_starCtrl.value),
        );
      },
    );
  }

  Widget _buildCrown() {
    // Show success Lottie if reward just claimed, otherwise the medal badge.
    if (_isClaimed) {
      return const AppLottieOnce(
        asset: 'success',
        size: 120,
      );
    }
    return AppLottie.medalBadge(size: 120, repeat: true);
  }

  Widget _buildTitle() {
    return AnimatedBuilder(
      animation: _shimmerCtrl,
      builder: (_, __) {
        return ShaderMask(
          shaderCallback: (bounds) => LinearGradient(
            colors: const [_amber, _gold, Colors.white, _gold, _gold2],
            stops: [
              0.0,
              (_shimmerCtrl.value * 0.8).clamp(0.0, 0.8),
              _shimmerCtrl.value.clamp(0.0, 1.0),
              (_shimmerCtrl.value + 0.2).clamp(0.0, 1.0),
              1.0,
            ],
          ).createShader(bounds),
          child: Text(
            'Founding Pioneer',
            style: GoogleFonts.playfairDisplay(
              fontSize: 30,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              letterSpacing: 0.5,
            ),
            textAlign: TextAlign.center,
          ),
        );
      },
    );
  }

  Widget _buildSubtitle() {
    return Text(
      'You arrived before the world knew.\nYou are one of the rare few who built the foundation.',
      style: GoogleFonts.ubuntu(
        fontSize: 13.5,
        color: const Color(0xFFD4A843),
        height: 1.55,
      ),
      textAlign: TextAlign.center,
    );
  }

  Widget _buildCutoffBadge() {
    final isClaimedOrDone = _alreadyClaimed || _isClaimed;
    final isConcluded = PreRegisterRewardService.isPreRegConcluded;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(50),
        border: Border.all(color: _gold.withValues(alpha: 0.4)),
        gradient: LinearGradient(
          colors: [
            _gold.withValues(alpha: 0.14),
            _amber.withValues(alpha: 0.08),
          ],
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isClaimedOrDone
                ? Icons.verified_rounded
                : (isConcluded ? Icons.history_toggle_off_rounded : Icons.access_time_filled_rounded),
            color: _gold,
            size: 15,
          ),
          const SizedBox(width: 7),
          Flexible(
            child: Text(
              isClaimedOrDone
                  ? 'Founding Pioneer Active • Pre-Registration Verified'
                  : (isConcluded
                      ? 'Pre-Registration Concluded (Oct 25) • Early Founder Pass'
                      : 'Eligible: Register on or before Oct 25, 2026 at 11:59 PM'),
              textAlign: TextAlign.center,
              style: GoogleFonts.ubuntu(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: _gold,
                letterSpacing: 0.2,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPerkRow(_PerkData perk) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: const Color(0xFF1F1507),
          border: Border.all(
            color: _gold.withValues(alpha: 0.18),
          ),
        ),
        child: Row(
          children: [
            ProfessionalIcon(perk.icon, size: 22, color: _gold),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    perk.title,
                    style: GoogleFonts.ubuntu(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFFFFE08A),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    perk.subtitle,
                    style: GoogleFonts.ubuntu(
                      fontSize: 11.5,
                      color: const Color(0xFF9E8A5A),
                      height: 1.4,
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

  Widget _buildClaimButton() {
    if (_alreadyClaimed || _isClaimed) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: const LinearGradient(
            colors: [Color(0xFF1A4A1A), Color(0xFF0D2B0D)],
          ),
          border: Border.all(color: Colors.greenAccent.withValues(alpha: 0.4)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.verified_rounded, color: Colors.greenAccent, size: 20),
            const SizedBox(width: 10),
            Text(
              'Pioneer Pack Claimed',
              style: GoogleFonts.ubuntu(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: Colors.greenAccent,
              ),
            ),
          ],
        ),
      );
    }

    return GestureDetector(
      onTap: _isClaiming ? null : _handleClaim,
      child: AnimatedBuilder(
        animation: _shimmerCtrl,
        builder: (_, __) {
          return Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              gradient: LinearGradient(
                colors: const [_gold, _amber, _gold2, _gold],
                stops: [
                  0.0,
                  _shimmerCtrl.value,
                  (_shimmerCtrl.value + 0.1).clamp(0.0, 1.0),
                  1.0,
                ],
              ),
              boxShadow: [
                BoxShadow(
                  color: _gold.withValues(alpha: 0.45),
                  blurRadius: 24,
                  spreadRadius: 1,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: _isClaiming
                ? Center(child: AppLottie.loading(size: 40))
                : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const ProfessionalIcon('GIFT', size: 18),
                      const SizedBox(width: 10),
                      Flexible(
                        child: Text(
                          'Claim Founding Pioneer Pack',
                          style: GoogleFonts.ubuntu(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                            color: Colors.black,
                            letterSpacing: 0.3,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
          );
        },
      ),
    );
  }

  Widget _buildDismissButton() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Center(
        child: TextButton(
          onPressed: () => Navigator.of(context, rootNavigator: true).pop(),
          child: Text(
            _isClaimed || _alreadyClaimed ? 'Close' : 'Remind me later',
            style: GoogleFonts.ubuntu(
              fontSize: 13,
              color: const Color(0xFF8A7040),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Data
// ---------------------------------------------------------------------------

class _PerkData {
  final String icon;
  final String title;
  final String subtitle;
  const _PerkData({
    required this.icon,
    required this.title,
    required this.subtitle,
  });
}

// ---------------------------------------------------------------------------
// Particle painter
// ---------------------------------------------------------------------------

class _StarFieldPainter extends CustomPainter {
  final double t;
  _StarFieldPainter(this.t);

  static final _rng = math.Random(42);
  static final _stars = List.generate(40, (_) {
    return _Star(
      x: _rng.nextDouble(),
      y: _rng.nextDouble(),
      r: _rng.nextDouble() * 1.8 + 0.5,
      phase: _rng.nextDouble(),
    );
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;
    for (final s in _stars) {
      final alpha = ((math.sin((t + s.phase) * math.pi * 2) + 1) / 2);
      paint.color = const Color(0xFFFFD700).withValues(alpha: alpha * 0.5);
      canvas.drawCircle(
        Offset(s.x * size.width, s.y * size.height),
        s.r,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_StarFieldPainter old) => true;
}

class _Star {
  final double x, y, r, phase;
  const _Star({
    required this.x,
    required this.y,
    required this.r,
    required this.phase,
  });
}
