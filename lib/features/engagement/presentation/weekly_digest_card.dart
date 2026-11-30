import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/database/database.dart';
import '../../../core/theme/velvet_colors.dart';

class WeeklyDigestData {
  final int ideasThisWeek;
  final int ideasLastWeek;
  final int researchThisWeek;
  final int jobsThisWeek;
  final int projectsThisWeek;
  final int sprintsThisWeek;
  final int currentStreak;
  final String bestDay;
  final int totalIdeasAllTime;
  final int totalResearchAllTime;
  final int totalJobsAllTime;
  final List<int> dailyIdeaCounts;
  final DateTime weekStart;

  const WeeklyDigestData({
    required this.ideasThisWeek,
    required this.ideasLastWeek,
    required this.researchThisWeek,
    required this.jobsThisWeek,
    this.projectsThisWeek = 0,
    required this.sprintsThisWeek,
    required this.currentStreak,
    required this.bestDay,
    required this.totalIdeasAllTime,
    this.totalResearchAllTime = 0,
    this.totalJobsAllTime = 0,
    this.dailyIdeaCounts = const [0, 0, 0, 0, 0, 0, 0],
    required this.weekStart,
  });

  int get ideaDelta => ideasThisWeek - ideasLastWeek;
  bool get ideaUp => ideaDelta >= 0;

  String get weekLabel {
    final fmt = DateFormat('MMM d');
    final end = weekStart.add(const Duration(days: 6));
    return '${fmt.format(weekStart)} - ${fmt.format(end)}';
  }
}

final weeklyDigestProvider =
    FutureProvider.autoDispose<WeeklyDigestData?>((ref) async {
  final db = ref.watch(requiredDatabaseProvider);
  return _buildDigest(db);
});

Future<WeeklyDigestData?> _buildDigest(VelvetDatabase db) async {
  final now = DateTime.now();
  final weekStart = now.subtract(Duration(days: now.weekday - 1));
  final thisWeekStart = DateTime(weekStart.year, weekStart.month, weekStart.day);
  final lastWeekStart = thisWeekStart.subtract(const Duration(days: 7));

  final allIdeas = await db.managers.ideas.get();
  final ideasThisWeek =
      allIdeas.where((i) => i.createdAt.isAfter(thisWeekStart)).length;
  final ideasLastWeek = allIdeas
      .where((i) =>
          i.createdAt.isAfter(lastWeekStart) &&
          i.createdAt.isBefore(thisWeekStart))
      .length;

  final allResearch = await db.managers.researchPapers.get();
  final researchThisWeek =
      allResearch.where((r) => r.createdAt.isAfter(thisWeekStart)).length;

  final allJobs = await db.managers.jobApplications.get();
  final jobsThisWeek =
      allJobs.where((j) => j.createdAt.isAfter(thisWeekStart)).length;

  final allProjects = await db.managers.projects.get();
  final projectsThisWeek =
      allProjects.where((p) => p.createdAt.isAfter(thisWeekStart)).length;

  final prefs = await SharedPreferences.getInstance();
  final sprintsThisWeek = prefs.getInt('sprint_count_today') ?? 0;

  const dayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  final dayCounts = List.filled(7, 0);
  for (final idea in allIdeas) {
    if (idea.createdAt.isAfter(thisWeekStart)) {
      final dow = idea.createdAt.weekday - 1;
      if (dow >= 0 && dow < 7) dayCounts[dow]++;
    }
  }
  int maxIdx = 0;
  for (int i = 1; i < 7; i++) {
    if (dayCounts[i] > dayCounts[maxIdx]) maxIdx = i;
  }
  final bestDay = dayCounts[maxIdx] > 0 ? dayNames[maxIdx] : '--';
  final streak = prefs.getInt('streak_current_days') ?? 0;

  return WeeklyDigestData(
    ideasThisWeek: ideasThisWeek,
    ideasLastWeek: ideasLastWeek,
    researchThisWeek: researchThisWeek,
    jobsThisWeek: jobsThisWeek,
    projectsThisWeek: projectsThisWeek,
    sprintsThisWeek: sprintsThisWeek,
    currentStreak: streak,
    bestDay: bestDay,
    totalIdeasAllTime: allIdeas.length,
    totalResearchAllTime: allResearch.length,
    totalJobsAllTime: allJobs.length,
    dailyIdeaCounts: dayCounts,
    weekStart: thisWeekStart,
  );
}

class WeeklyDigestCard extends ConsumerWidget {
  const WeeklyDigestCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final digestAsync = ref.watch(weeklyDigestProvider);
    return digestAsync.when(
      loading: () => const SizedBox.shrink(),
      error: (_, __) => const SizedBox.shrink(),
      data: (digest) {
        if (digest == null) return const SizedBox.shrink();
        return Container(
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: VelvetColors.cardSurface(context),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: VelvetColors.border(context)),
          ),
          child: Row(
            children: [
              const Icon(Icons.bar_chart_rounded,
                  color: Color(0xFF10B981), size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Week of ${digest.weekLabel} - ${digest.ideasThisWeek} ideas',
                  style: TextStyle(
                    color: VelvetColors.textPrimary(context),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              TextButton(
                onPressed: () => showWeeklyDigestModal(context),
                child: const Text('View', style: TextStyle(fontSize: 12)),
              ),
            ],
          ),
        );
      },
    );
  }
}

Future<void> showWeeklyDigestModal(BuildContext context) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    useSafeArea: true,
    builder: (ctx) => DraggableScrollableSheet(
      initialChildSize: 0.64,
      minChildSize: 0.42,
      maxChildSize: 0.90,
      expand: false,
      builder: (_, scrollController) => Container(
        decoration: BoxDecoration(
          color: VelvetColors.surface(ctx),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border.all(
            color: const Color(0xFF10B981).withValues(alpha: 0.45),
            width: 1.3,
          ),
        ),
        child: Consumer(
          builder: (context, ref, _) {
            final digestAsync = ref.watch(weeklyDigestProvider);
            return digestAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(
                child: Text('Error: $e',
                    style: const TextStyle(color: Colors.redAccent)),
              ),
              data: (digest) {
                if (digest == null) {
                  return Center(
                    child: Text(
                      'No data yet - start adding ideas.',
                      style:
                          TextStyle(color: VelvetColors.textSecondary(context)),
                    ),
                  );
                }
                return _DigestModalContent(
                  digest: digest,
                  scrollController: scrollController,
                );
              },
            );
          },
        ),
      ),
    ),
  );
}

class _DigestModalContent extends StatelessWidget {
  final WeeklyDigestData digest;
  final ScrollController scrollController;

  const _DigestModalContent({
    required this.digest,
    required this.scrollController,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const dayNames = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    final maxCount =
        digest.dailyIdeaCounts.fold<int>(1, (a, b) => a > b ? a : b);
    final deltaStr =
        digest.ideaDelta >= 0 ? '+${digest.ideaDelta}' : '${digest.ideaDelta}';

    return ListView(
      controller: scrollController,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
      children: [
        Center(
          child: Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: VelvetColors.border(context),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: const Color(0xFF10B981).withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                    color: const Color(0xFF10B981).withValues(alpha: 0.35)),
              ),
              child: const Icon(Icons.bar_chart_rounded,
                  color: Color(0xFF10B981), size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Weekly Digest',
                    style: TextStyle(
                      color: VelvetColors.textPrimary(context),
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    digest.weekLabel,
                    style: const TextStyle(
                      color: Color(0xFF10B981),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: (digest.ideaUp ? const Color(0xFF10B981) : Colors.orange)
                    .withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color:
                      (digest.ideaUp ? const Color(0xFF10B981) : Colors.orange)
                          .withValues(alpha: 0.4),
                ),
              ),
              child: Text(
                '$deltaStr vs last wk',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color:
                      digest.ideaUp ? const Color(0xFF10B981) : Colors.orange,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            _FullStatCard(
              icon: Icons.lightbulb_outline_rounded,
              label: 'Ideas',
              value: digest.ideasThisWeek,
              sub: '${digest.totalIdeasAllTime} total',
              color: const Color(0xFFF59E0B),
            ),
            const SizedBox(width: 8),
            _FullStatCard(
              icon: Icons.rocket_launch_outlined,
              label: 'Projects',
              value: digest.projectsThisWeek,
              sub: 'this wk',
              color: const Color(0xFF8B5CF6),
            ),
            const SizedBox(width: 8),
            _FullStatCard(
              icon: Icons.science_outlined,
              label: 'Research',
              value: digest.researchThisWeek,
              sub: '${digest.totalResearchAllTime} total',
              color: const Color(0xFF3B82F6),
            ),
            const SizedBox(width: 8),
            _FullStatCard(
              icon: Icons.work_outline_rounded,
              label: 'Jobs',
              value: digest.jobsThisWeek,
              sub: '${digest.totalJobsAllTime} total',
              color: const Color(0xFF10B981),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: VelvetColors.cardSurface(context),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: VelvetColors.border(context)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    'Weekly Idea Cadence',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: VelvetColors.textPrimary(context),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    'Best: ${digest.bestDay} · ${digest.sprintsThisWeek} sprints · ${digest.currentStreak}d',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: VelvetColors.textSecondary(context),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 46,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: List.generate(7, (i) {
                    final count = i < digest.dailyIdeaCounts.length
                        ? digest.dailyIdeaCounts[i]
                        : 0;
                    final frac =
                        count > 0 ? (count / maxCount).clamp(0.18, 1.0) : 0.1;
                    return Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Container(
                            height: 28 * frac,
                            margin: const EdgeInsets.symmetric(horizontal: 5),
                            decoration: BoxDecoration(
                              color: count > 0
                                  ? const Color(0xFF10B981)
                                  : (isDark ? Colors.white12 : Colors.black12),
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            dayNames[i],
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w600,
                              color: VelvetColors.textSecondary(context),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color:
                const Color(0xFF6366F1).withValues(alpha: isDark ? 0.14 : 0.08),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: const Color(0xFF6366F1).withValues(alpha: 0.35),
            ),
          ),
          child: Row(
            children: [
              const Icon(Icons.auto_awesome_rounded,
                  color: Color(0xFF6366F1), size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'PARIYOJANA Wrapped',
                      style: TextStyle(
                        color: VelvetColors.textPrimary(context),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'Year-in-review unlocks in December.',
                      style: TextStyle(
                        color: VelvetColors.textSecondary(context),
                        fontSize: 10.5,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.lock_clock_outlined,
                  color: VelvetColors.textSecondary(context), size: 17),
            ],
          ),
        ),
      ],
    );
  }
}

class _FullStatCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final int value;
  final String sub;
  final Color color;

  const _FullStatCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.sub,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: isDark ? 0.12 : 0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(height: 3),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '$value',
                style: TextStyle(
                  color: color,
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            const SizedBox(height: 1),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                style: TextStyle(
                  color: VelvetColors.textPrimary(context),
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                sub,
                style: TextStyle(
                  color: VelvetColors.textSecondary(context),
                  fontSize: 9,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
