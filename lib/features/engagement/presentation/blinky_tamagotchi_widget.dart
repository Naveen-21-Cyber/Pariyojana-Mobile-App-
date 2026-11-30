// lib/features/engagement/presentation/blinky_tamagotchi_widget.dart
// PARIYOJANA — Scholar Blinky Companion Widget & Modal Redesign
// High-fidelity 3D mascot presentation with mood-reactive glow, satiety/cooldown control,
// and Cyber-Glass HUD check-in modal. Zero emoji icons. All IconData.

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../domain/blinky_tamagotchi_models.dart';
import 'blinky_tamagotchi_provider.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Mood → Color mapping
// ─────────────────────────────────────────────────────────────────────────────
Color _moodColor(BlinkyMood mood) {
  switch (mood) {
    case BlinkyMood.sleeping:
      return const Color(0xFF475569);
    case BlinkyMood.excited:
      return const Color(0xFF8B5CF6);
    case BlinkyMood.thriving:
      return const Color(0xFF10B981);
    case BlinkyMood.content:
      return const Color(0xFF0EA5E9);
    case BlinkyMood.hungry:
      return const Color(0xFFF59E0B);
    case BlinkyMood.sad:
      return const Color(0xFF6366F1);
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// BlinkyAvatar — High-fidelity 3D Companion Mascot with Dynamic Halo
// ─────────────────────────────────────────────────────────────────────────────
class BlinkyAvatar extends StatefulWidget {
  final BlinkyMood mood;
  final BlinkyStage stage;
  final double size;
  final VoidCallback? onPet;

  const BlinkyAvatar({
    super.key,
    required this.mood,
    required this.stage,
    this.size = 110,
    this.onPet,
  });

  @override
  State<BlinkyAvatar> createState() => _BlinkyAvatarState();
}

class _BlinkyAvatarState extends State<BlinkyAvatar>
    with TickerProviderStateMixin {
  late AnimationController _bounceCtrl;
  late AnimationController _pulseCtrl;
  late AnimationController _rotateCtrl;
  late Animation<double> _bounce;
  late Animation<double> _pulse;

  @override
  void initState() {
    super.initState();

    _bounceCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat(reverse: true);

    _bounce = Tween<double>(begin: 0.0, end: -6.0).animate(
      CurvedAnimation(parent: _bounceCtrl, curve: Curves.easeInOut),
    );

    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);

    _pulse = CurvedAnimation(parent: _pulseCtrl, curve: Curves.easeInOut);

    _rotateCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 14),
    )..repeat();
  }

  @override
  void dispose() {
    _bounceCtrl.dispose();
    _pulseCtrl.dispose();
    _rotateCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mc = _moodColor(widget.mood);
    final s = widget.size;

    return GestureDetector(
      onTap: widget.onPet,
      child: AnimatedBuilder(
        animation: Listenable.merge([_bounceCtrl, _pulseCtrl, _rotateCtrl]),
        builder: (_, __) {
          final pv = _pulse.value;
          return Transform.translate(
            offset: Offset(0, _bounce.value),
            child: SizedBox(
              width: s,
              height: s,
              child: Stack(
                alignment: Alignment.center,
                clipBehavior: Clip.none,
                children: [
                  // Outer glowing mood halo
                  Container(
                    width: s * 0.95,
                    height: s * 0.95,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: mc.withValues(alpha: 0.35 + pv * 0.25),
                          blurRadius: 20 + pv * 10,
                          spreadRadius: 2 + pv * 3,
                        ),
                      ],
                    ),
                  ),

                  // Animated rotating cyber orbit ring (for Scholar & Sovereign)
                  if (widget.stage == BlinkyStage.adult || widget.stage == BlinkyStage.legendary)
                    RotationTransition(
                      turns: _rotateCtrl,
                      child: Container(
                        width: s * 1.06,
                        height: s * 1.06,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: mc.withValues(alpha: 0.45),
                            width: 1.5,
                          ),
                        ),
                      ),
                    ),

                  // Circular container holding the high-res 3D Blinky Character
                  Container(
                    width: s * 0.88,
                    height: s * 0.88,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          mc.withValues(alpha: 0.25),
                          const Color(0xFF1E1538),
                          const Color(0xFF0F0B1A),
                        ],
                      ),
                      border: Border.all(
                        color: mc.withValues(alpha: 0.65 + pv * 0.25),
                        width: 2.0,
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(s),
                      child: Image.asset(
                        'assets/branding/BlinkyOrg.png',
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Center(
                          child: Icon(
                            Icons.smart_toy_rounded,
                            size: s * 0.5,
                            color: mc,
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Mood badge pill on bottom-right
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0B1020),
                        shape: BoxShape.circle,
                        border: Border.all(color: mc, width: 1.5),
                        boxShadow: [
                          BoxShadow(
                            color: mc.withValues(alpha: 0.5),
                            blurRadius: 6,
                          ),
                        ],
                      ),
                      child: Icon(
                        _moodIcon(widget.mood),
                        size: s * 0.2,
                        color: mc,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  static IconData _moodIcon(BlinkyMood mood) {
    switch (mood) {
      case BlinkyMood.sleeping:
        return Icons.bedtime_rounded;
      case BlinkyMood.excited:
        return Icons.bolt_rounded;
      case BlinkyMood.thriving:
        return Icons.trending_up_rounded;
      case BlinkyMood.content:
        return Icons.sentiment_satisfied_rounded;
      case BlinkyMood.hungry:
        return Icons.restaurant_rounded;
      case BlinkyMood.sad:
        return Icons.sentiment_dissatisfied_rounded;
    }
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Stat bar widget
// ─────────────────────────────────────────────────────────────────────────────
class _StatBar extends StatelessWidget {
  final IconData icon;
  final String label;
  final double value; // 0.0–1.0
  final Color color;

  const _StatBar({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 11,
              color: Colors.white60,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: value.clamp(0.0, 1.0),
                backgroundColor: Colors.white.withValues(alpha: 0.08),
                valueColor: AlwaysStoppedAnimation<Color>(color),
                minHeight: 5,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            '${(value * 100).round()}%',
            style: GoogleFonts.inter(
              fontSize: 10,
              color: color.withValues(alpha: 0.95),
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// BlinkyTamagotchiCard — Redesigned Cyber-Glass Companion Card
// ─────────────────────────────────────────────────────────────────────────────
class BlinkyTamagotchiCard extends ConsumerWidget {
  const BlinkyTamagotchiCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(blinkyTamagotchiProvider);
    final notifier = ref.read(blinkyTamagotchiProvider.notifier);
    final mc = _moodColor(state.currentMood);

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF0C101F),
            Color(0xFF141A30),
            Color(0xFF0A0E1A),
          ],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: mc.withValues(alpha: 0.35),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: mc.withValues(alpha: 0.12),
            blurRadius: 28,
            offset: const Offset(0, 6),
          ),
          const BoxShadow(
            color: Colors.black87,
            blurRadius: 16,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          children: [
            // Ambient accent light in upper right
            Positioned(
              top: -30,
              right: -30,
              child: Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: mc.withValues(alpha: 0.08),
                ),
              ),
            ),

            Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── Header row ──────────────────────────────────────────
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      BlinkyAvatar(
                        mood: state.currentMood,
                        stage: state.currentStage,
                        size: 78,
                        onPet: () => notifier.pet(),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      state.stageTitle,
                                      style: GoogleFonts.syne(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                _PillBadge(
                                  icon: Icons.local_fire_department_rounded,
                                  label: '${state.checkInStreak}d',
                                  color: const Color(0xFFF97316),
                                ),
                                const SizedBox(width: 4),
                                _PillBadge(
                                  icon: Icons.auto_awesome_rounded,
                                  label: 'LV.${state.currentStage.index + 1}',
                                  color: mc,
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            // Companion Thought in speech balloon
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                              decoration: BoxDecoration(
                                color: const Color(0xFF080C16),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.white12),
                              ),
                              child: Text(
                                state.companionThought,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(
                                  fontSize: 11.5,
                                  color: Colors.white70,
                                  height: 1.35,
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            // Mood badge
                            _MoodChip(mood: state.currentMood, color: mc),
                          ],
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 14),
                  const Divider(color: Colors.white10, height: 1),
                  const SizedBox(height: 12),

                  // ── Stat bars ────────────────────────────────────────────
                  _StatBar(
                    icon: Icons.bolt_rounded,
                    label: 'Energy',
                    value: state.hungerLevel / 100.0,
                    color: const Color(0xFFFBBF24),
                  ),
                  _StatBar(
                    icon: Icons.favorite_rounded,
                    label: 'Affinity',
                    value: (state.affinityPoints / 500.0).clamp(0.0, 1.0),
                    color: const Color(0xFFF472B6),
                  ),

                  const SizedBox(height: 12),

                  // ── Action buttons ───────────────────────────────────────
                  Row(
                    children: [
                      // Feed button with satiety and cooldown check!
                      _FeedButton(
                        state: state,
                        onFeed: () async {
                          final fed = await notifier.feed();
                          if (!fed && context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(state.isFull
                                    ? 'Blinky is completely full (100%)! Energy is at maximum.'
                                    : 'Blinky is digesting. Next feed available in ${state.feedCooldownMinutesRemaining} min.'),
                                backgroundColor: const Color(0xFF0A0A0C),
                                behavior: SnackBarBehavior.floating,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                            );
                          }
                        },
                      ),
                      const SizedBox(width: 8),
                      _ActionBtn(
                        icon: Icons.pets_rounded,
                        label: 'Pet (+5)',
                        color: const Color(0xFFF472B6),
                        onTap: () => notifier.pet(),
                      ),
                      const SizedBox(width: 8),
                      _ActionBtn(
                        icon: Icons.verified_rounded,
                        label: 'Check-In',
                        color: mc,
                        onTap: () => showBlinkyDailyCheckinModal(context),
                        flex: 2,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FeedButton extends StatelessWidget {
  final BlinkyTamagotchiState state;
  final VoidCallback onFeed;

  const _FeedButton({required this.state, required this.onFeed});

  @override
  Widget build(BuildContext context) {
    final bool canFeed = state.canFeed;
    final bool isFull = state.isFull;

    IconData icon;
    String label;
    Color color;

    if (canFeed) {
      icon = Icons.restaurant_rounded;
      label = 'Feed (+35)';
      color = const Color(0xFFFBBF24);
    } else if (isFull) {
      icon = Icons.check_circle_rounded;
      label = 'Full';
      color = const Color(0xFF10B981);
    } else {
      icon = Icons.hourglass_top_rounded;
      label = '${state.feedCooldownMinutesRemaining}m';
      color = Colors.white38;
    }

    return Expanded(
      flex: 1,
      child: GestureDetector(
        onTap: onFeed,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: color.withValues(alpha: canFeed ? 0.12 : 0.06),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: color.withValues(alpha: canFeed ? 0.3 : 0.15),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(height: 3),
              Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PillBadge extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _PillBadge({required this.icon, required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 10, color: color),
          const SizedBox(width: 3),
          Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _MoodChip extends StatelessWidget {
  final BlinkyMood mood;
  final Color color;

  const _MoodChip({required this.mood, required this.color});

  String get _label {
    switch (mood) {
      case BlinkyMood.sleeping:
        return 'Resting';
      case BlinkyMood.excited:
        return 'Hyped';
      case BlinkyMood.thriving:
        return 'Thriving';
      case BlinkyMood.content:
        return 'Content';
      case BlinkyMood.hungry:
        return 'Hungry';
      case BlinkyMood.sad:
        return 'Needs Care';
    }
  }

  IconData get _icon {
    switch (mood) {
      case BlinkyMood.sleeping:
        return Icons.bedtime_rounded;
      case BlinkyMood.excited:
        return Icons.bolt_rounded;
      case BlinkyMood.thriving:
        return Icons.trending_up_rounded;
      case BlinkyMood.content:
        return Icons.sentiment_satisfied_rounded;
      case BlinkyMood.hungry:
        return Icons.restaurant_rounded;
      case BlinkyMood.sad:
        return Icons.sentiment_dissatisfied_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(_icon, size: 11, color: color),
          const SizedBox(width: 4),
          Text(
            _label,
            style: GoogleFonts.inter(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  final int flex;

  const _ActionBtn({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
    this.flex = 1,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      flex: flex,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withValues(alpha: 0.25)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(height: 3),
              Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Companion Sheet Modal — Opens full interactive Blinky card on demand
// ─────────────────────────────────────────────────────────────────────────────
void showBlinkyCompanionModal(BuildContext context) {
  showModalBottomSheet(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    useSafeArea: true,
    builder: (_) => const SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: BlinkyTamagotchiCard(),
    ),
  );
}

// ─────────────────────────────────────────────────────────────────────────────
// Daily Check-In Modal — Redesigned Cyber-Glass HUD Sheet
// ─────────────────────────────────────────────────────────────────────────────
void showBlinkyDailyCheckinModal(BuildContext context) {
  showModalBottomSheet(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    useSafeArea: true,
    builder: (_) => const _BlinkyCheckinSheet(),
  );
}

class _BlinkyCheckinSheet extends ConsumerStatefulWidget {
  const _BlinkyCheckinSheet();

  @override
  ConsumerState<_BlinkyCheckinSheet> createState() => _BlinkyCheckinSheetState();
}

class _BlinkyCheckinSheetState extends ConsumerState<_BlinkyCheckinSheet> {
  String _selectedMood = 'focused';
  final _goalCtrl = TextEditingController();

  static const _moods = [
    _MoodOption('focused', Icons.center_focus_strong_rounded, Color(0xFF0EA5E9)),
    _MoodOption('energized', Icons.bolt_rounded, Color(0xFFFBBF24)),
    _MoodOption('creative', Icons.palette_rounded, Color(0xFFEC4899)),
    _MoodOption('calm', Icons.spa_rounded, Color(0xFF10B981)),
    _MoodOption('tired', Icons.bedtime_rounded, Color(0xFF6366F1)),
    _MoodOption('stressed', Icons.warning_rounded, Color(0xFFF97316)),
  ];

  @override
  void dispose() {
    _goalCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_goalCtrl.text.trim().isEmpty) return;
    final notifier = ref.read(blinkyTamagotchiProvider.notifier);
    await notifier.checkIn(
      mood: _selectedMood,
      focusGoal: _goalCtrl.text.trim(),
    );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final blinky = ref.watch(blinkyTamagotchiProvider);
    final mc = _moodColor(blinky.currentMood);

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF0E1326),
            Color(0xFF080C18),
          ],
        ),
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(
          top: BorderSide(color: Color(0xFF8B5CF6), width: 1.5),
        ),
      ),
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Handle
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Avatar + greeting
              Center(
                child: BlinkyAvatar(
                  mood: blinky.currentMood,
                  stage: blinky.currentStage,
                  size: 88,
                ),
              ),
              const SizedBox(height: 12),
              Center(
                child: Text(
                  'Mindful Check-In with Scholar Blinky',
                  style: GoogleFonts.syne(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Center(
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF141A30),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: mc.withValues(alpha: 0.3)),
                  ),
                  child: Text(
                    blinky.companionThought,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: Colors.white70,
                      height: 1.4,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),

              // Reward Banner
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF8B5CF6).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFF8B5CF6).withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.auto_awesome_rounded, size: 12, color: Color(0xFFC084FC)),
                      const SizedBox(width: 4),
                      Text(
                        '+50 XP & +25 Affinity on Check-In',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFFC084FC),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 20),

              // Mood selector
              Text(
                'How are you feeling right now?',
                style: GoogleFonts.syne(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Colors.white70,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _moods.map((m) {
                  final sel = _selectedMood == m.key;
                  return GestureDetector(
                    onTap: () => setState(() => _selectedMood = m.key),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: sel
                            ? m.color.withValues(alpha: 0.22)
                            : Colors.white.withValues(alpha: 0.04),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: sel ? m.color : Colors.white12,
                          width: sel ? 1.5 : 1,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(m.icon, size: 15, color: sel ? m.color : Colors.white38),
                          const SizedBox(width: 6),
                          Text(
                            m.key,
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: sel ? m.color : Colors.white60,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),

              const SizedBox(height: 20),

              // Focus goal input
              Text(
                "Today's high-impact milestone goal",
                style: GoogleFonts.syne(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Colors.white70,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                decoration: BoxDecoration(
                  color: const Color(0xFF0B1020),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: mc.withValues(alpha: 0.35)),
                ),
                child: TextField(
                  controller: _goalCtrl,
                  style: GoogleFonts.inter(fontSize: 14, color: Colors.white),
                  maxLines: 2,
                  decoration: InputDecoration(
                    filled: false,
                    fillColor: Colors.transparent,
                    hintText: 'What is your single most important goal today?',
                    hintStyle: GoogleFonts.inter(
                      fontSize: 13,
                      color: Colors.white24,
                    ),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.all(14),
                  ),
                ),
              ),

              const SizedBox(height: 20),

              // Submit button
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _submit,
                  icon: const Icon(Icons.check_circle_rounded, size: 18),
                  label: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'Complete Daily Check-In',
                      style: GoogleFonts.syne(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                        letterSpacing: 0.2,
                      ),
                    ),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: mc,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}

class _MoodOption {
  final String key;
  final IconData icon;
  final Color color;
  const _MoodOption(this.key, this.icon, this.color);
}
