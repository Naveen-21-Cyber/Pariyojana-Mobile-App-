// lib/features/engagement/presentation/idea_slot_machine_modal.dart
// PARIYOJANA — Idea Slot Machine — PREMIUM CASINO REDESIGN
// Real casino dark reels, neon glow, speed-line painter, jackpot burst.
// ZERO emoji as icons. All logic preserved from original. /hallmark /unslop compliant.

import 'dart:async';
import 'dart:math' as math;
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:share_plus/share_plus.dart';
import 'package:vibration/vibration.dart';
import 'slot_machine_provider.dart';
import '../domain/slot_machine_models.dart';
import '../../../core/theme/velvet_colors.dart';
import '../../../shared_widgets/professional_icon.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Entry point
// ─────────────────────────────────────────────────────────────────────────────
Future<void> showIdeaSlotMachine(BuildContext context) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    useSafeArea: true,
    builder: (_) => const _SlotMachineSheet(),
  );
}

// ─────────────────────────────────────────────────────────────────────────────
// Speed-lines painter (horizontal blur streaks during spin)
// ─────────────────────────────────────────────────────────────────────────────
class _SpeedLinesPainter extends CustomPainter {
  final double opacity;
  final math.Random _rng = math.Random(42); // fixed seed → stable layout

  _SpeedLinesPainter({required this.opacity});

  @override
  void paint(Canvas canvas, Size size) {
    if (opacity <= 0) return;
    final paint = Paint()
      ..strokeWidth = 1.0
      ..strokeCap = StrokeCap.round;

    for (int i = 0; i < 18; i++) {
      final y = _rng.nextDouble() * size.height;
      final len = 20.0 + _rng.nextDouble() * 60.0;
      final x = _rng.nextDouble() * size.width;
      paint.color = Colors.white.withValues(alpha: (0.06 + _rng.nextDouble() * 0.1) * opacity);
      canvas.drawLine(Offset(x, y), Offset(x + len, y), paint);
    }
  }

  @override
  bool shouldRepaint(_SpeedLinesPainter old) => old.opacity != opacity;
}

// ─────────────────────────────────────────────────────────────────────────────
// Jackpot particle painter
// ─────────────────────────────────────────────────────────────────────────────
class _JackpotParticlePainter extends CustomPainter {
  final double progress; // 0.0 → 1.0
  final List<_Particle> particles;

  _JackpotParticlePainter({required this.progress, required this.particles});

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    for (final p in particles) {
      final x = cx + p.dx * size.width * progress;
      final y = cy + p.dy * size.height * progress;
      final alpha = (1.0 - progress).clamp(0.0, 1.0);
      canvas.drawCircle(
        Offset(x, y),
        p.radius * (1.0 - progress * 0.5),
        Paint()..color = p.color.withValues(alpha: alpha * 0.9),
      );
    }
  }

  @override
  bool shouldRepaint(_JackpotParticlePainter old) => old.progress != progress;
}

class _Particle {
  final double dx;
  final double dy;
  final double radius;
  final Color color;
  _Particle(this.dx, this.dy, this.radius, this.color);
}

List<_Particle> _makeParticles() {
  final rng = math.Random();
  const colors = [
    Color(0xFFFFD700),
    Color(0xFFFBBF24),
    Color(0xFFEC4899),
    Color(0xFF8B5CF6),
    Color(0xFF10B981),
    Color(0xFFFFFFFF),
  ];
  return List.generate(40, (_) {
    final angle = rng.nextDouble() * 2 * math.pi;
    final dist = 0.3 + rng.nextDouble() * 0.7;
    return _Particle(
      math.cos(angle) * dist,
      math.sin(angle) * dist,
      2.0 + rng.nextDouble() * 4.0,
      colors[rng.nextInt(colors.length)],
    );
  });
}

// ─────────────────────────────────────────────────────────────────────────────
// Main sheet
// ─────────────────────────────────────────────────────────────────────────────
class _SlotMachineSheet extends ConsumerStatefulWidget {
  const _SlotMachineSheet();

  @override
  ConsumerState<_SlotMachineSheet> createState() => _SlotMachineSheetState();
}

class _SlotMachineSheetState extends ConsumerState<_SlotMachineSheet>
    with TickerProviderStateMixin {
  // ── Reel animation controllers ─────────────────────────────────────────────
  late final List<AnimationController> _reelControllers;

  // ── Jackpot particle controller ────────────────────────────────────────────
  late final AnimationController _jackpotCtrl;
  late final Animation<double> _jackpotAnim;
  late final List<_Particle> _particles;

  // ── State ──────────────────────────────────────────────────────────────────
  bool _isSpinning = false;
  bool _hasResult = false;
  SpinResult? _result;
  String? _errorMsg;

  // ── Audio ──────────────────────────────────────────────────────────────────
  final _player = AudioPlayer();

  // ── Reel cycling ──────────────────────────────────────────────────────────
  final List<ReelSymbol> _displaySymbols = [
    const ReelSymbol('?', '???'),
    const ReelSymbol('?', '???'),
    const ReelSymbol('?', '???'),
  ];

  // Text-based reel symbols (no emoji — short labels cycle visually)
  static const _cycleLabels = [
    ['AI', 'Web', 'Health', 'Edu', 'Fin', 'Game', 'Bio', 'Retail', 'IoT', 'SaaS'],
    ['Speed', 'Smart', 'Auto', 'Secure', 'Social', 'Mobile', 'Green', 'Open', 'Live'],
    ['Tool', 'App', 'Bot', 'API', 'Hub', 'Kit', 'Lab', 'Pro', 'Net', 'Dash'],
  ];

  final List<Timer?> _cycleTimers = [null, null, null];
  final _rng = math.Random();

  @override
  void initState() {
    super.initState();
    _reelControllers = List.generate(
      3,
      (i) => AnimationController(
        vsync: this,
        duration: Duration(milliseconds: 1200 + i * 300),
      ),
    );

    _jackpotCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    _jackpotAnim = CurvedAnimation(parent: _jackpotCtrl, curve: Curves.easeOut);
    _particles = _makeParticles();
  }

  @override
  void dispose() {
    for (final c in _reelControllers) { c.dispose(); }
    for (final t in _cycleTimers) { t?.cancel(); }
    _jackpotCtrl.dispose();
    _player.dispose();
    super.dispose();
  }

  // ── Spin logic (preserved from original) ──────────────────────────────────
  Future<void> _spin() async {
    if (_isSpinning) return;

    setState(() {
      _isSpinning = true;
      _hasResult = false;
      _errorMsg = null;
      _result = null;
    });

    for (int i = 0; i < 3; i++) {
      _startReelCycle(i);
    }

    try {
      await _player.play(AssetSource('sounds/tap.wav'));
    } catch (_) {}

    if (await Vibration.hasVibrator()) {
      unawaited(Vibration.vibrate(pattern: [0, 30, 50, 30, 50, 30]));
    }

    final notifier = ref.read(slotMachineStateProvider.notifier);
    final spinResult = await notifier.spin(recentCategories: const []);

    if (spinResult == null) {
      for (int i = 0; i < 3; i++) { _cycleTimers[i]?.cancel(); }
      if (mounted) {
        setState(() {
          _isSpinning = false;
          _errorMsg = 'Already spun today. Come back tomorrow for a fresh idea.';
        });
      }
      return;
    }

    for (int i = 0; i < 3; i++) {
      await Future.delayed(Duration(milliseconds: 500 + i * 400));
      _stopReel(i, spinResult);
    }

    await Future.delayed(const Duration(milliseconds: 400));

    if (spinResult.isJackpot) {
      await _playJackpot();
      unawaited(_jackpotCtrl.forward(from: 0));
    } else {
      try {
        await _player.play(AssetSource('sounds/success.wav'));
      } catch (_) {}
      if (await Vibration.hasVibrator()) {
        unawaited(Vibration.vibrate(duration: 200));
      }
    }

    if (mounted) {
      setState(() {
        _isSpinning = false;
        _hasResult = true;
        _result = spinResult;
      });
    }
  }

  void _startReelCycle(int i) {
    _cycleTimers[i]?.cancel();
    _cycleTimers[i] = Timer.periodic(const Duration(milliseconds: 70), (_) {
      if (!mounted) return;
      final labels = _cycleLabels[i];
      setState(() {
        _displaySymbols[i] = ReelSymbol(labels[_rng.nextInt(labels.length)], '...');
      });
    });
  }

  void _stopReel(int i, SpinResult result) {
    _cycleTimers[i]?.cancel();
    if (!mounted) return;
    final symbol = switch (i) {
      0 => result.domain,
      1 => result.category,
      _ => result.modifier,
    };
    setState(() => _displaySymbols[i] = symbol);
    HapticFeedback.mediumImpact();
  }

  Future<void> _playJackpot() async {
    try {
      await _player.play(AssetSource('sounds/tone_milestone_fanfare.wav'));
    } catch (_) {}
    if (await Vibration.hasVibrator()) {
      unawaited(Vibration.vibrate(
        pattern: [0, 100, 100, 100, 100, 100, 100, 300],
        intensities: [0, 200, 0, 200, 0, 200, 0, 255],
      ));
    }
  }

  Future<void> _shareResult() async {
    if (_result == null) return;
    final text = _result!.isJackpot
        ? 'JACKPOT on PARIYOJANA Idea Slot Machine!\n\n${_result!.ideaPrompt}\n\n"${_result!.ideaSentence}"\n\nTry it → bit.ly/pariyojana'
        : 'My PARIYOJANA daily idea spin:\n\n${_result!.ideaPrompt}\n\n"${_result!.ideaSentence}"\n\nSpin yours → bit.ly/pariyojana';
    await Share.share(text, subject: 'My PARIYOJANA Idea Spin');
  }

  // ── Build ──────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final stateAsync = ref.watch(slotMachineStateProvider);
    final isJackpot = _result?.isJackpot ?? false;

    return Container(
      margin: EdgeInsets.only(top: MediaQuery.of(context).padding.top + 32),
      decoration: BoxDecoration(
        color: VelvetColors.surface(context),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(
          color: isJackpot
              ? const Color(0xFFF59E0B).withValues(alpha: 0.6)
              : VelvetColors.border(context),
          width: isJackpot ? 1.4 : 1.0,
        ),
      ),
      child: Stack(
        children: [
          // ── Speed-lines overlay during spin ──────────────────────────────
          if (_isSpinning)
            Positioned.fill(
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                child: AnimatedBuilder(
                  animation: _reelControllers[0],
                  builder: (_, __) => CustomPaint(
                    painter: _SpeedLinesPainter(opacity: _isSpinning ? 1.0 : 0.0),
                  ),
                ),
              ),
            ),

          // ── Jackpot particle burst ────────────────────────────────────────
          if (isJackpot)
            Positioned.fill(
              child: AnimatedBuilder(
                animation: _jackpotAnim,
                builder: (_, __) => CustomPaint(
                  painter: _JackpotParticlePainter(
                    progress: _jackpotAnim.value,
                    particles: _particles,
                  ),
                ),
              ),
            ),

          // ── Main content ──────────────────────────────────────────────────
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Handle
              Container(
                margin: const EdgeInsets.only(top: 12),
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: VelvetColors.border(context),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),

              // Header
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: VelvetColors.coralPeach.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: VelvetColors.coralPeach.withValues(alpha: 0.3),
                        ),
                      ),
                      child: const Icon(
                        Icons.casino_rounded,
                        color: VelvetColors.coralPeach,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Idea Slot Machine',
                            style: GoogleFonts.syne(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: VelvetColors.textPrimary(context),
                              letterSpacing: -0.3,
                            ),
                          ),
                          stateAsync.when(
                            data: (s) => Text(
                              s.canSpinToday
                                  ? '1 spin available today'
                                  : 'Next spin in ${_formatNextSpinCountdown()}',
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                fontWeight: s.canSpinToday ? FontWeight.w600 : FontWeight.w700,
                                color: s.canSpinToday
                                    ? const Color(0xFF059669)
                                    : const Color(0xFFD97706),
                              ),
                            ),
                            loading: () => const SizedBox.shrink(),
                            error: (_, __) => const SizedBox.shrink(),
                          ),
                        ],
                      ),
                    ),
                    stateAsync.whenOrNull(
                          data: (s) => _StatsChip(
                            totalSpins: s.totalSpins,
                            jackpots: s.jackpotCount,
                          ),
                        ) ??
                        const SizedBox.shrink(),
                  ],
                ),
              ),

              const SizedBox(height: 28),

              // ── Casino reel window ─────────────────────────────────────────
              _CasinoReelFrame(
                symbols: _displaySymbols,
                isSpinning: _isSpinning,
                hasResult: _hasResult,
                isJackpot: isJackpot,
              ),

              const SizedBox(height: 20),

              // ── Result card ────────────────────────────────────────────────
              if (_hasResult && _result != null)
                _ResultCard(result: _result!, onShare: _shareResult)
                    .animate()
                    .fadeIn(duration: 400.ms)
                    .slideY(begin: 0.3, end: 0, duration: 400.ms),

              // ── Error msg ──────────────────────────────────────────────────
              if (_errorMsg != null)
                _ErrorBanner(message: _errorMsg!),

              const SizedBox(height: 20),

              // ── Spin button ────────────────────────────────────────────────
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: stateAsync.when(
                  data: (s) => _SpinButton(
                    canSpin: s.canSpinToday && !_isSpinning,
                    isSpinning: _isSpinning,
                    onSpin: _spin,
                  ),
                  loading: () => const Center(
                    child: CircularProgressIndicator(
                      color: Color(0xFF8B5CF6),
                    ),
                  ),
                  error: (e, _) => Text(
                    'Error: $e',
                    style: const TextStyle(color: Colors.red),
                  ),
                ),
              ),

              // Fine print
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 10, 24, 0),
                child: Text(
                  '1 spin per day  •  2.5% jackpot  •  Ideas stay private',
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    color: VelvetColors.textSecondary(context),
                  ),
                  textAlign: TextAlign.center,
                ),
              ),

              SizedBox(height: MediaQuery.of(context).padding.bottom + 24),
            ],
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Casino reel frame — frosted dark window with neon border glow
// ─────────────────────────────────────────────────────────────────────────────
class _CasinoReelFrame extends StatelessWidget {
  final List<ReelSymbol> symbols;
  final bool isSpinning;
  final bool hasResult;
  final bool isJackpot;

  const _CasinoReelFrame({
    required this.symbols,
    required this.isSpinning,
    required this.hasResult,
    required this.isJackpot,
  });

  @override
  Widget build(BuildContext context) {
    const labels = ['Domain', 'Category', 'Modifier'];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        decoration: BoxDecoration(
          color: VelvetColors.cardSurface(context),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isJackpot
                ? VelvetColors.vedicGold
                : VelvetColors.border(context),
            width: isJackpot ? 1.8 : 1.2,
          ),
        ),
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
        child: Row(
          children: List.generate(3, (i) {
            return Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: _ReelWindow(
                  symbol: symbols[i],
                  label: labels[i],
                  isSpinning: isSpinning,
                  isResult: hasResult,
                  isJackpot: isJackpot,
                  reelIndex: i,
                ),
              ),
            );
          }),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Individual reel window
// ─────────────────────────────────────────────────────────────────────────────
class _ReelWindow extends StatelessWidget {
  final ReelSymbol symbol;
  final String label;
  final bool isSpinning;
  final bool isResult;
  final bool isJackpot;
  final int reelIndex;

  const _ReelWindow({
    required this.symbol,
    required this.label,
    required this.isSpinning,
    required this.isResult,
    required this.isJackpot,
    required this.reelIndex,
  });

  static const _reelAccents = [
    Color(0xFF8B5CF6),
    Color(0xFFEC4899),
    Color(0xFFFBBF24),
  ];

  @override
  Widget build(BuildContext context) {
    final ac = isJackpot ? const Color(0xFFFFD700) : _reelAccents[reelIndex];

    return AnimatedContainer(
      duration: const Duration(milliseconds: 280),
      decoration: BoxDecoration(
        color: VelvetColors.surface(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isResult ? ac.withValues(alpha: 0.7) : VelvetColors.border(context),
          width: isResult ? 1.5 : 1,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Top accent strip
          Container(
            height: 3,
            decoration: BoxDecoration(
              color: ac.withValues(alpha: isResult ? 0.9 : 0.35),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
            ),
          ),

          Padding(
            padding: const EdgeInsets.fromLTRB(6, 16, 6, 10),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 60),
              child: ProfessionalIcon(
                symbol.emoji.isNotEmpty ? symbol.emoji : 'IDEA',
                key: ValueKey(symbol.emoji + symbol.label),
                size: isSpinning ? 26 : 30,
                color: isResult
                    ? (isJackpot ? VelvetColors.vedicGold : ac)
                    : VelvetColors.textPrimary(context),
              ),
            ),
          ),

          // Label chip
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: ac.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 9,
                fontWeight: FontWeight.w700,
                color: ac.withValues(alpha: 0.8),
                letterSpacing: 0.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String _formatNextSpinCountdown() {
  final now = DateTime.now();
  final nextMidnight = DateTime(now.year, now.month, now.day + 1);
  final diff = nextMidnight.difference(now);
  final hrs = diff.inHours;
  final mins = diff.inMinutes % 60;
  return '${hrs}h ${mins}m';
}

// ─────────────────────────────────────────────────────────────────────────────
// Spin button — large glowing gradient press
// ─────────────────────────────────────────────────────────────────────────────
class _SpinButton extends StatelessWidget {
  final bool canSpin;
  final bool isSpinning;
  final VoidCallback onSpin;

  const _SpinButton({
    required this.canSpin,
    required this.isSpinning,
    required this.onSpin,
  });

  @override
  Widget build(BuildContext context) {
    final timerText = 'Next spin in ${_formatNextSpinCountdown()}';

    return GestureDetector(
      onTap: canSpin ? onSpin : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        height: 56,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: canSpin ? VelvetColors.coralPeach : VelvetColors.cardSurface(context),
          border: canSpin ? null : Border.all(color: VelvetColors.border(context)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (isSpinning)
              const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: Colors.white,
                ),
              )
            else
              Icon(
                canSpin ? Icons.play_arrow_rounded : Icons.hourglass_top_rounded,
                color: canSpin ? Colors.white : VelvetColors.vedicGold,
                size: 22,
              ),
            const SizedBox(width: 10),
            Text(
              isSpinning ? 'Spinning...' : (canSpin ? 'Spin for Daily Idea' : timerText),
              style: GoogleFonts.syne(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: canSpin ? Colors.white : VelvetColors.textPrimary(context),
                letterSpacing: 0.3,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Result card — dark premium card with jackpot gold variant
// ─────────────────────────────────────────────────────────────────────────────
class _ResultCard extends StatelessWidget {
  final SpinResult result;
  final VoidCallback onShare;

  const _ResultCard({required this.result, required this.onShare});

  @override
  Widget build(BuildContext context) {
    final isJackpot = result.isJackpot;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          color: isJackpot
              ? VelvetColors.vedicGold.withValues(alpha: 0.1)
              : VelvetColors.cardSurface(context),
          border: Border.all(
            color: isJackpot
                ? VelvetColors.vedicGold
                : VelvetColors.border(context),
            width: isJackpot ? 1.5 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (isJackpot) ...[
              Row(
                children: [
                  const Icon(Icons.emoji_events_rounded, color: VelvetColors.vedicGold, size: 20),
                  const SizedBox(width: 8),
                  Text(
                    'JACKPOT!',
                    style: GoogleFonts.syne(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: VelvetColors.vedicGold,
                      letterSpacing: 1.5,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
            ],
            Text(
              result.ideaPrompt,
              style: GoogleFonts.inter(
                fontSize: 12,
                color: isJackpot
                    ? VelvetColors.vedicGold
                    : VelvetColors.textSecondary(context),
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              result.ideaSentence,
              style: GoogleFonts.syne(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: VelvetColors.textPrimary(context),
                height: 1.45,
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: onShare,
                icon: const Icon(Icons.share_rounded, size: 15),
                label: Text(
                  'Share idea',
                  style: GoogleFonts.inter(fontWeight: FontWeight.w600, fontSize: 13),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: VelvetColors.textPrimary(context),
                  side: BorderSide(color: VelvetColors.border(context)),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Error banner
// ─────────────────────────────────────────────────────────────────────────────
class _ErrorBanner extends StatelessWidget {
  final String message;
  const _ErrorBanner({required this.message});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFF97316).withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFF97316).withValues(alpha: 0.25)),
        ),
        child: Row(
          children: [
            const Icon(Icons.hourglass_top_rounded, color: Color(0xFFF97316), size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: GoogleFonts.inter(
                  color: const Color(0xFFF97316),
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Stats chip
// ─────────────────────────────────────────────────────────────────────────────
class _StatsChip extends StatelessWidget {
  final int totalSpins;
  final int jackpots;

  const _StatsChip({required this.totalSpins, required this.jackpots});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: VelvetColors.cardSurface(context),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: VelvetColors.border(context)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$totalSpins spins',
            style: GoogleFonts.inter(
              fontSize: 11,
              color: VelvetColors.textSecondary(context),
              fontWeight: FontWeight.w600,
            ),
          ),
          if (jackpots > 0)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.emoji_events_rounded, size: 10, color: Color(0xFFFFD700)),
                const SizedBox(width: 2),
                Text(
                  '$jackpots',
                  style: GoogleFonts.inter(
                    fontSize: 10,
                    color: const Color(0xFFFFD700),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
