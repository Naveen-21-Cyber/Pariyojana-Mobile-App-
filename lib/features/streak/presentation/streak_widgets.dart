import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/theme/velvet_colors.dart';
import '../../../core/haptics/haptic_service.dart';
import '../domain/streak_models.dart';
import 'streak_provider.dart';
import '../../../shared_widgets/app_lottie.dart';
import '../data/streak_repository.dart';
import '../../engagement/presentation/diya_flame_widget.dart';

// ─── Streak Celebration Dialog ────────────────────────────────────────────────

/// Duolingo-style full-screen celebration when a milestone is hit.
/// Call via [StreakCelebrationDialog.show] — it self-dismisses after 3 s or on tap.
class StreakCelebrationDialog extends StatefulWidget {
  final StreakMilestone milestone;
  final WidgetRef ref;

  const StreakCelebrationDialog({
    super.key,
    required this.milestone,
    required this.ref,
  });

  static Future<void> show(BuildContext context, StreakMilestone milestone, WidgetRef ref) {
    unawaited(HapticService().turboPulse());
    return showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Streak Milestone',
      barrierColor: Colors.black87,
      transitionDuration: const Duration(milliseconds: 450),
      transitionBuilder: (ctx, a1, a2, child) {
        final curved = CurvedAnimation(parent: a1, curve: Curves.elasticOut);
        return ScaleTransition(scale: curved, child: FadeTransition(opacity: a1, child: child));
      },
      pageBuilder: (ctx, _, __) => StreakCelebrationDialog(milestone: milestone, ref: ref),
    );
  }

  @override
  State<StreakCelebrationDialog> createState() => _StreakCelebrationDialogState();
}

class _StreakCelebrationDialogState extends State<StreakCelebrationDialog>
    with TickerProviderStateMixin {
  late final AnimationController _flameCtrl;
  late final AnimationController _particleCtrl;
  late final Animation<double> _flameAnim;

  final _particles = List.generate(24, (i) => _Particle(i));

  @override
  void initState() {
    super.initState();
    _flameCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))
      ..repeat(reverse: true);
    _flameAnim = Tween(begin: 0.92, end: 1.08).animate(
      CurvedAnimation(parent: _flameCtrl, curve: Curves.easeInOut),
    );
    _particleCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..forward();

    // Auto-dismiss after 4 s
    Future.delayed(const Duration(seconds: 4), () {
      if (mounted) _dismiss();
    });
  }

  void _dismiss() async {
    await widget.ref
        .read(streakProvider.notifier)
        .markMilestoneSeen(widget.milestone.days);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _flameCtrl.dispose();
    _particleCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GestureDetector(
      onTap: _dismiss,
      child: Center(
        child: AnimatedBuilder(
          animation: Listenable.merge([_flameCtrl, _particleCtrl]),
          builder: (ctx, _) => Stack(
            alignment: Alignment.center,
            children: [
              // Confetti particles
              ..._particles.map((p) => _ParticleDot(p: p, t: _particleCtrl.value)),

              // Main card
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 32),
                padding: const EdgeInsets.all(32),
                decoration: BoxDecoration(
                  color: isDark ? VelvetColors.darkCard : Colors.white,
                  borderRadius: BorderRadius.circular(32),
                  border: Border.all(
                    color: const Color(0xFFFF6D00).withValues(alpha: 0.4),
                    width: 2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFFF6D00).withValues(alpha: 0.35),
                      blurRadius: 48,
                      spreadRadius: 4,
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Tiered animated Diya flame
                    ScaleTransition(
                      scale: _flameAnim,
                      child: SizedBox(
                        width: 80,
                        height: 115,
                        child: DiyaFlameWidget(
                          days: widget.milestone.days,
                          size: 80,
                          showLabel: false,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Milestone title
                    Text(
                      widget.milestone.title,
                      style: GoogleFonts.syne(
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                        color: const Color(0xFFFF6D00),
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 6),

                    // Day count badge
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFFFF6D00), Color(0xFFFFB300)],
                        ),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '${widget.milestone.days} DAY STREAK',
                        style: GoogleFonts.syne(
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                          letterSpacing: 1.4,
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),

                    // Message
                    Text(
                      widget.milestone.message,
                      style: GoogleFonts.inter(
                        fontSize: 14.5,
                        height: 1.55,
                        color: isDark ? VelvetColors.darkTextSecondary : const Color(0xFF4A4A4A),
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),

                    // Continue button
                    GestureDetector(
                      onTap: _dismiss,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 14),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFFFF6D00), Color(0xFFE040FB)],
                          ),
                          borderRadius: BorderRadius.circular(50),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFFFF6D00).withValues(alpha: 0.4),
                              blurRadius: 16,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Text(
                          'Keep It Going!',
                          style: GoogleFonts.syne(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Confetti particle helpers ────────────────────────────────────────────────

class _Particle {
  final double angle;
  final double radius;
  final double size;
  final Color color;
  final double speed;

  _Particle(int i)
      : angle  = (i * (math.pi * 2 / 24)),
        radius = 80 + (i % 5) * 28.0,
        size   = 6 + (i % 3) * 4.0,
        color  = _particleColors[i % _particleColors.length],
        speed  = 0.6 + (i % 4) * 0.15;

  static const _particleColors = [
    Color(0xFFFF6D00), Color(0xFFFFB300), Color(0xFFE040FB),
    Color(0xFF5C6FFF), Color(0xFF00E5FF), Color(0xFF00C896),
    Color(0xFFFF4500), Color(0xFFFFD580),
  ];
}

class _ParticleDot extends StatelessWidget {
  final _Particle p;
  final double t;
  const _ParticleDot({required this.p, required this.t});

  @override
  Widget build(BuildContext context) {
    final progress = (t * p.speed).clamp(0.0, 1.0);
    final dist = p.radius * Curves.easeOut.transform(progress);
    final opacity = (1.0 - Curves.easeIn.transform(progress)).clamp(0.0, 1.0);
    return Transform.translate(
      offset: Offset(
        math.cos(p.angle) * dist,
        math.sin(p.angle) * dist,
      ),
      child: Opacity(
        opacity: opacity,
        child: Container(
          width: p.size,
          height: p.size,
          decoration: BoxDecoration(
            color: p.color,
            shape: BoxShape.circle,
          ),
        ),
      ),
    );
  }
}

// ─── Streak Card (Full) — for Dashboard/Settings ───────────────────────────────

/// Full-size Duolingo-inspired streak card showing:
/// - Flame icon + streak count
/// - Last 7 days calendar (filled = active, empty = missed)
/// - Freeze shields
/// - CTA if streak is at risk
class StreakCard extends ConsumerWidget {
  const StreakCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final streakAsync = ref.watch(streakProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return streakAsync.when(
      loading: () => const _StreakCardSkeleton(),
      error: (_, __) => const SizedBox.shrink(),
      data: (snap) => _StreakCardBody(snap: snap, isDark: isDark),
    );
  }
}

class _StreakCardBody extends ConsumerWidget {
  final StreakSnapshot snap;
  final bool isDark;

  const _StreakCardBody({required this.snap, required this.isDark});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nextGoal = _nextTierTarget(snap.currentDays);
    final progress = nextGoal.$2 > 0
        ? (snap.currentDays / nextGoal.$2).clamp(0.0, 1.0)
        : 1.0;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? const [
                  Color(0xFF000000),
                  Color(0xFF120602),
                  Color(0xFF000000),
                ]
              : const [
                  Color(0xFF1F0C03),
                  Color(0xFF2E1105),
                  Color(0xFF150602),
                ],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFFFF6D00).withValues(alpha: 0.55),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFFF5722).withValues(alpha: 0.16),
            blurRadius: 14,
            spreadRadius: 1,
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header row ──────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
            child: Row(
              children: [
                Expanded(
                  child: _FlameCounter(days: snap.currentDays, completedToday: snap.completedToday),
                ),
                const SizedBox(width: 6),
                GestureDetector(
                  onTap: () => DuolingoStreakCalendarModal.show(context, snap),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFF6D00).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFFF6D00).withValues(alpha: 0.35)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.calendar_month_rounded, size: 12, color: Color(0xFFFFB300)),
                        const SizedBox(width: 3),
                        Text(
                          'Calendar',
                          style: GoogleFonts.syne(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFFFFB300),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 5),
                if (snap.isAtRisk)
                  _AtRiskBadge(hasFreeze: snap.freezeCount > 0, ref: ref),
                if (!snap.isAtRisk && snap.completedToday)
                  _DoneChip(),
              ],
            ),
          ),

          // ── Next Tier Milestone Progress ────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'Next: ${nextGoal.$1}',
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFFFB300),
                      ),
                    ),
                    const Spacer(),
                    Text(
                      nextGoal.$2 > 0
                          ? '${snap.currentDays}/${nextGoal.$2} days'
                          : 'Max Tier Reached',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: Colors.white.withValues(alpha: 0.72),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 4.5,
                    backgroundColor: Colors.white12,
                    valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFFFF9100)),
                  ),
                ),
              ],
            ),
          ),

          // ── Streak Repair progress banner (if in 3-day recovery) ──
          if (snap.isUnderRepair)
            Container(
              margin: const EdgeInsets.fromLTRB(14, 4, 14, 4),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFF261105),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: const Color(0xFFFF9100).withValues(alpha: 0.7),
                  width: 1.2,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.healing_rounded, color: Color(0xFFFFB300), size: 14),
                      const SizedBox(width: 6),
                      Text(
                        'Streak Repair in Progress',
                        style: GoogleFonts.syne(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFFFFB300),
                        ),
                      ),
                      const Spacer(),
                      Text(
                        'Day ${snap.recoveryDays}/3',
                        style: GoogleFonts.syne(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: snap.recoveryDays / 3.0,
                      backgroundColor: Colors.white12,
                      valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFFFF9100)),
                      minHeight: 5,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Use app 3 days in a row to restore your ${snap.brokenStreakDays}-day streak!',
                    style: const TextStyle(fontSize: 10, color: Colors.white70),
                  ),
                ],
              ),
            ),

          // ── 7-day calendar strip (Sunday to Saturday) ────────────
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: _WeekCalendarStrip(snap: snap),
          ),

          // ── Stats row ───────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 2, 14, 2),
            child: Row(
              children: [
                _StatChip(
                  label: 'Best',
                  value: '${snap.longestDays}d',
                  icon: Icons.emoji_events_rounded,
                  color: VelvetColors.vedicGold,
                ),
                const SizedBox(width: 6),
                _StatChip(
                  label: 'Total',
                  value: '${snap.totalDaysActive}d',
                  icon: Icons.calendar_today_rounded,
                  color: VelvetColors.electricCyan,
                ),
                const Spacer(),
                _FreezeShields(count: snap.freezeCount),
              ],
            ),
          ),

          // ── Quick Kindle / Ignite CTA ────────────────────────────
          if (!snap.completedToday)
            GestureDetector(
              onTap: () async {
                await ref.read(streakProvider.notifier).recordActivity();
                unawaited(HapticService().turboPulse());
              },
              child: Container(
                margin: const EdgeInsets.fromLTRB(14, 8, 14, 2),
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFFF3D00), Color(0xFFFF9100)],
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.local_fire_department_rounded, color: Colors.white, size: 16),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        "Kindle Today's Sacred Flame",
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.syne(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

          if (snap.isAtRisk && snap.freezeCount > 0)
            _FreezeButton(ref: ref),

          const SizedBox(height: 10),
        ],
      ),
    );
  }

  (String, int) _nextTierTarget(int days) {
    if (days < 1) return ('Rising Spark', 1);
    if (days < 7) return ('Golden Flicker', 7);
    if (days < 14) return ('Blazing Flame', 14);
    if (days < 30) return ('Cosmic Fire', 30);
    if (days < 100) return ('Blue Lotus Inferno', 100);
    if (days < 365) return ('Eternal Surya', 365);
    return ('Eternal Surya', 0);
  }
}

// ── Sub-widgets ───────────────────────────────────────────────────────────────

class _FlameCounter extends StatefulWidget {
  final int days;
  final bool completedToday;
  const _FlameCounter({required this.days, this.completedToday = true});
  @override
  State<_FlameCounter> createState() => _FlameCounterState();
}

class _FlameCounterState extends State<_FlameCounter>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
    _scale = Tween(begin: 0.94, end: 1.06).animate(
      CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final isActive = widget.days > 0;
    return Row(
      children: [
        AnimatedBuilder(
          animation: _scale,
          builder: (_, __) => Transform.scale(
            scale: isActive ? _scale.value : 1.0,
            child: DiyaFlameWidget(
              days: widget.days,
              size: 38,
              completedToday: widget.completedToday,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.days.toString(),
              style: GoogleFonts.syne(
                fontSize: 34,
                fontWeight: FontWeight.w900,
                color: widget.completedToday
                    ? const Color(0xFFFFB300)
                    : const Color(0xFF00E676),
                height: 1.0,
                shadows: [
                  Shadow(
                    color: widget.completedToday
                        ? const Color(0xFFFF5722)
                        : const Color(0xFF00E676),
                    blurRadius: 16,
                  ),
                ],
              ),
            ),
            Text(
              isActive ? 'day streak' : 'Start today',
              style: GoogleFonts.syne(
                fontSize: 10.5,
                color: widget.completedToday
                    ? const Color(0xFFFF8A00)
                    : const Color(0xFF00E676),
                fontWeight: FontWeight.w800,
                letterSpacing: 1.2,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _WeekCalendarStrip extends StatelessWidget {
  final StreakSnapshot snap;

  const _WeekCalendarStrip({required this.snap});

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    // Sunday to Saturday: Sunday is 7 in Dart DateTime, 7 % 7 = 0.
    final daysSinceSunday = today.weekday % 7;
    final sunday = DateTime(today.year, today.month, today.day)
        .subtract(Duration(days: daysSinceSunday));
    final days = List.generate(7, (i) => sunday.add(Duration(days: i)));
    final weekLabels = ['S', 'M', 'T', 'W', 'T', 'F', 'S'];

    final activeDates = snap.activeDates;
    final completedToday = snap.completedToday;
    final firstInstall = snap.firstInstallDate;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: days.asMap().entries.map((entry) {
        final index = entry.key;
        final day = entry.value;
        final dayStr = _dateStr(day);
        final isToday = dayStr == _dateStr(today);
        final isPast = day.isBefore(DateTime(today.year, today.month, today.day));
        final isBeforeInstall = dayStr.compareTo(firstInstall) < 0;

        // Completed: active in recorded dates or (today and completed)
        final bool isCompleted = activeDates.contains(dayStr) || (isToday && completedToday);

        return _DayDot(
          label: weekLabels[index],
          filled: isCompleted,
          isToday: isToday,
          day: day.day,
          isPast: isPast,
          isBeforeInstall: isBeforeInstall,
        );
      }).toList(),
    );
  }

  static String _dateStr(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';
}

class _DayDot extends StatelessWidget {
  final String label;
  final bool filled;
  final bool isToday;
  final int day;
  final bool isPast;
  final bool isBeforeInstall;

  const _DayDot({
    required this.label,
    required this.filled,
    required this.isToday,
    required this.day,
    this.isPast = false,
    this.isBeforeInstall = false,
  });

  @override
  Widget build(BuildContext context) {
    final isMissed = isPast && !filled && !isBeforeInstall;

    Color borderColor;
    Color? bgColor;
    Gradient? gradient;
    List<BoxShadow>? shadows;
    Widget content;

    if (filled) {
      // Completed: Vibrant Orange Flame 
      gradient = const LinearGradient(
        colors: [Color(0xFFFF6D00), Color(0xFFFFB300)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );
      borderColor = const Color(0xFFFF8F00);
      shadows = [
        BoxShadow(
          color: const Color(0xFFFF6D00).withValues(alpha: 0.5),
          blurRadius: 10,
        )
      ];
      content = const Icon(
        Icons.local_fire_department_rounded,
        size: 18,
        color: Colors.white,
      );
    } else if (isToday) {
      // Pending Today: Emerald Green Flame 
      bgColor = const Color(0xFF052314);
      borderColor = const Color(0xFF00E676);
      shadows = [
        BoxShadow(
          color: const Color(0xFF00E676).withValues(alpha: 0.4),
          blurRadius: 10,
        )
      ];
      content = const Icon(
        Icons.local_fire_department_rounded,
        size: 18,
        color: Color(0xFF00E676),
      );
    } else if (isMissed) {
      // Missed Past Day: Red Indicator 
      bgColor = const Color(0xFF260808);
      borderColor = const Color(0xFFEF4444);
      shadows = [
        BoxShadow(
          color: const Color(0xFFEF4444).withValues(alpha: 0.25),
          blurRadius: 6,
        )
      ];
      content = Text(
        day.toString(),
        style: const TextStyle(
          fontSize: 12,
          color: Color(0xFFEF4444),
          fontWeight: FontWeight.w700,
        ),
      );
    } else {
      // Future or Before Install: Subtle outline
      bgColor = const Color(0xFF260F05);
      borderColor = const Color(0xFFFF6D00).withValues(alpha: 0.25);
      content = Text(
        day.toString(),
        style: TextStyle(
          fontSize: 12,
          color: const Color(0xFFFFAB91).withValues(alpha: 0.5),
          fontWeight: FontWeight.w500,
        ),
      );
    }

    return Column(
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 9,
            color: isToday
                ? const Color(0xFF00E676)
                : Colors.white38,
            fontWeight: isToday ? FontWeight.w800 : FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: gradient,
            color: bgColor,
            border: Border.all(
              color: borderColor,
              width: (filled || isToday || isMissed) ? 1.8 : 1.0,
            ),
            boxShadow: shadows,
          ),
          child: Center(child: content),
        ),
      ],
    );
  }
}

class _FreezeShields extends StatelessWidget {
  final int count;
  const _FreezeShields({required this.count});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: List.generate(3, (i) => Padding(
        padding: const EdgeInsets.only(left: 3),
        child: Icon(
          i < count ? Icons.shield_rounded : Icons.shield_outlined,
          size: 18,
          color: i < count ? const Color(0xFF5C6FFF) : Colors.white24,
        ),
      )),
    );
  }
}

class _StatChip extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _StatChip({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text(label, style: TextStyle(fontSize: 10, color: color.withValues(alpha: 0.8))),
          const SizedBox(width: 4),
          Text(value, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: color)),
        ],
      ),
    );
  }
}

class _AtRiskBadge extends StatelessWidget {
  final bool hasFreeze;
  final WidgetRef ref;

  const _AtRiskBadge({required this.hasFreeze, required this.ref});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.red.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.red.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.warning_amber_rounded, size: 14, color: Colors.redAccent),
          const SizedBox(width: 4),
          Text(
            hasFreeze ? 'At Risk — Use Shield!' : 'Streak at risk!',
            style: const TextStyle(fontSize: 10, color: Colors.redAccent, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class _DoneChip extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: VelvetColors.mint.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: VelvetColors.mint.withValues(alpha: 0.5)),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Lottie done animation capped at 30fps; loops so the chip stays lively.
          AppLottie(asset: 'done', size: 22, repeat: true),
          SizedBox(width: 4),
          Text(
            'Done today',
            style: TextStyle(
              fontSize: 10,
              color: Color(0xFF00C896),
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _FreezeButton extends ConsumerWidget {
  final WidgetRef ref;
  const _FreezeButton({required this.ref});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return GestureDetector(
      onTap: () async {
        unawaited(HapticFeedback.mediumImpact());
        final applied = await ref.read(streakProvider.notifier).applyFreeze();
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(applied
                ? 'Streak shield activated! Streak protected for today.'
                : 'No shields available.'),
            backgroundColor: applied
                ? const Color(0xFF5C6FFF)
                : Colors.red.shade700,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ));
        }
      },
      child: Container(
        margin: const EdgeInsets.fromLTRB(20, 8, 20, 0),
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF5C6FFF), Color(0xFF7B4FFF)],
          ),
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF5C6FFF).withValues(alpha: 0.4),
              blurRadius: 12,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.shield_rounded, size: 18, color: Colors.white),
            SizedBox(width: 8),
            Text(
              'Use Streak Shield to protect today',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StreakCardSkeleton extends StatelessWidget {
  const _StreakCardSkeleton();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      height: 140,
      decoration: BoxDecoration(
        color: Colors.white10,
        borderRadius: BorderRadius.circular(24),
      ),
    );
  }
}

// ─── Mini Streak Badge (compact — for AppBar / nav) ──────────────────────────

class StreakBadge extends ConsumerWidget {
  final bool compact;
  const StreakBadge({super.key, this.compact = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref.watch(streakProvider).when(
      loading: () => const SizedBox.shrink(),
      error: (_, __) => const SizedBox.shrink(),
      data: (snap) {
        if (snap.currentDays == 0) return const SizedBox.shrink();
        return GestureDetector(
          onTap: () => HapticFeedback.selectionClick(),
          child: Container(
            padding: compact
                ? const EdgeInsets.symmetric(horizontal: 8, vertical: 4)
                : const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFFF6D00), Color(0xFFFFB300)],
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFFF6D00).withValues(alpha: 0.4),
                  blurRadius: 8,
                )
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.local_fire_department_rounded,
                  size: 14,
                  color: Color(0xFFFF9E80),
                ),
                const SizedBox(width: 4),
                Text(
                  '${snap.currentDays}',
                  style: GoogleFonts.syne(
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// ─── Duolingo-Style Full Activity Calendar Modal ──────────────────────────────

class DuolingoStreakCalendarModal extends StatelessWidget {
  final StreakSnapshot snap;

  const DuolingoStreakCalendarModal({super.key, required this.snap});

  static Future<void> show(BuildContext context, StreakSnapshot snap) {
    unawaited(HapticService().lightTap());
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      useSafeArea: true,
      builder: (ctx) => DuolingoStreakCalendarModal(snap: snap),
    );
  }

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final firstDate = _parseDateSafe(snap.firstInstallDate, DateTime(2026, 10, 18));
    final months = _buildMonthList(firstDate, today);

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.88,
      ),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF1F0C03),
            Color(0xFF150602),
            Color(0xFF0C0301),
          ],
        ),
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(
          top: BorderSide(color: Color(0xFFFF6D00), width: 1.5),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // ── Drag Handle ─────────────────────────────────────────
          const SizedBox(height: 12),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.white24,
              borderRadius: BorderRadius.circular(2),
            ),
          ),

          // ── Header ──────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 16, 6),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFF6D00).withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.local_fire_department_rounded,
                    color: Color(0xFFFFB300),
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Streak Calendar',
                        style: GoogleFonts.syne(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          color: const Color(0xFFFFB300),
                        ),
                      ),
                      Text(
                        'Active since Oct 18, 2026 • Consistency Timeline',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          color: Colors.white60,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded, color: Colors.white70),
                ),
              ],
            ),
          ),

          // ── Legend Bar ──────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.04),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white10),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _legendItem(const Color(0xFFFF6D00), 'Completed'),
                  _legendItem(const Color(0xFF00E676), 'Today'),
                  _legendItem(const Color(0xFFEF4444), 'Missed'),
                ],
              ),
            ),
          ),

          // ── Quick Stats Strip ───────────────────────────────────
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
            child: Row(
              children: [
                Expanded(
                  child: _quickStat(
                    'Current',
                    '${snap.currentDays}d',
                    const Color(0xFFFF9100),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _quickStat(
                    'Best',
                    '${snap.longestDays}d',
                    const Color(0xFFFFB300),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _quickStat(
                    'Total Days',
                    '${snap.totalDaysActive}d',
                    const Color(0xFF00E5FF),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 8),
          const Divider(color: Colors.white10, height: 1),

          // ── Scrollable Month Grids (Newest Month First) ──────────
          Expanded(
            child: Builder(
              builder: (ctx) {
                final orderedMonths = months.reversed.toList();
                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                  itemCount: orderedMonths.length,
                  itemBuilder: (ctx, i) {
                    final monthDate = orderedMonths[i];
                    return _MonthCalendarView(
                      monthDate: monthDate,
                      today: today,
                      snap: snap,
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  static Widget _legendItem(Color color, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 6),
        Text(
          text,
          style: GoogleFonts.inter(
            fontSize: 11,
            color: Colors.white70,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  static Widget _quickStat(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: GoogleFonts.syne(
              fontSize: 16,
              fontWeight: FontWeight.w900,
              color: color,
            ),
          ),
          Text(
            label,
            style: const TextStyle(fontSize: 10, color: Colors.white60),
          ),
        ],
      ),
    );
  }

  static DateTime _parseDateSafe(String dateStr, DateTime fallback) {
    try {
      final parts = dateStr.split('-');
      if (parts.length == 3) {
        return DateTime(int.parse(parts[0]), int.parse(parts[1]), int.parse(parts[2]));
      }
    } catch (_) {}
    return fallback;
  }

  static List<DateTime> _buildMonthList(DateTime start, DateTime end) {
    final list = <DateTime>[];
    var cur = DateTime(start.year, start.month, 1);
    final last = DateTime(end.year, end.month, 1);
    while (!cur.isAfter(last)) {
      list.add(cur);
      cur = DateTime(cur.year, cur.month + 1, 1);
    }
    return list;
  }
}

class _MonthCalendarView extends StatelessWidget {
  final DateTime monthDate;
  final DateTime today;
  final StreakSnapshot snap;

  const _MonthCalendarView({
    required this.monthDate,
    required this.today,
    required this.snap,
  });

  static const _monthNames = [
    '', 'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December'
  ];

  static const _weekLabels = ['S', 'M', 'T', 'W', 'T', 'F', 'S'];

  @override
  Widget build(BuildContext context) {
    final year = monthDate.year;
    final month = monthDate.month;
    final firstDayOfMonth = DateTime(year, month, 1);
    // Sunday start: 7 % 7 = 0
    final leadingEmpty = firstDayOfMonth.weekday % 7;
    final daysInMonth = DateTime(year, month + 1, 0).day;

    final firstInstall = snap.firstInstallDate;
    final activeDates = snap.activeDates;
    final todayStr = _dateStr(today);

    return Container(
      margin: const EdgeInsets.only(bottom: 18),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF170903),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFFF6D00).withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Month Name
          Text(
            '${_monthNames[month]} $year',
            style: GoogleFonts.syne(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: const Color(0xFFFFB300),
            ),
          ),
          const SizedBox(height: 12),

          // Week header S M T W T F S
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: _weekLabels
                .map((w) => SizedBox(
                      width: 36,
                      child: Center(
                        child: Text(
                          w,
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: Colors.white38,
                          ),
                        ),
                      ),
                    ))
                .toList(),
          ),
          const SizedBox(height: 8),

          // Days Grid
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: leadingEmpty + daysInMonth,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 6,
              crossAxisSpacing: 4,
              childAspectRatio: 1.0,
            ),
            itemBuilder: (ctx, idx) {
              if (idx < leadingEmpty) {
                return const SizedBox.shrink();
              }
              final dayNum = idx - leadingEmpty + 1;
              final dayDate = DateTime(year, month, dayNum);
              final dayStr = _dateStr(dayDate);

              final isToday = dayStr == todayStr;
              final isPast = dayDate.isBefore(DateTime(today.year, today.month, today.day));
              final isBeforeInstall = dayStr.compareTo(firstInstall) < 0;
              final bool isCompleted = activeDates.contains(dayStr) || (isToday && snap.completedToday);

              return _CalendarDayCell(
                day: dayNum,
                isCompleted: isCompleted,
                isToday: isToday,
                isPast: isPast,
                isBeforeInstall: isBeforeInstall,
              );
            },
          ),
        ],
      ),
    );
  }

  static String _dateStr(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';
}

class _CalendarDayCell extends StatelessWidget {
  final int day;
  final bool isCompleted;
  final bool isToday;
  final bool isPast;
  final bool isBeforeInstall;

  const _CalendarDayCell({
    required this.day,
    required this.isCompleted,
    required this.isToday,
    required this.isPast,
    required this.isBeforeInstall,
  });

  @override
  Widget build(BuildContext context) {
    final isMissed = isPast && !isCompleted && !isBeforeInstall;

    if (isCompleted) {
      // Completed day: Orange flame badge (with subtle white ring if today)
      return Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFFFF6D00), Color(0xFFFFB300)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          shape: BoxShape.circle,
          border: isToday ? Border.all(color: Colors.white, width: 1.8) : null,
        ),
        child: const Center(
          child: Icon(
            Icons.local_fire_department_rounded,
            size: 18,
            color: Colors.white,
          ),
        ),
      );
    }

    if (isToday) {
      // Pending today: Green flame badge 
      return Container(
        decoration: BoxDecoration(
          color: const Color(0xFF052314),
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0xFF00E676), width: 1.8),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF00E676).withValues(alpha: 0.35),
              blurRadius: 6,
            ),
          ],
        ),
        child: const Center(
          child: Icon(
            Icons.local_fire_department_rounded,
            size: 16,
            color: Color(0xFF00E676),
          ),
        ),
      );
    }

    if (isMissed) {
      // Missed past day: Red dot indicator 
      return Container(
        decoration: BoxDecoration(
          color: const Color(0xFF230808),
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.6), width: 1.2),
        ),
        child: Center(
          child: Text(
            day.toString(),
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: Color(0xFFEF4444),
            ),
          ),
        ),
      );
    }

    // Future or before install
    return Center(
      child: Text(
        day.toString(),
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w500,
          color: isBeforeInstall ? Colors.white12 : Colors.white30,
        ),
      ),
    );
  }
}
