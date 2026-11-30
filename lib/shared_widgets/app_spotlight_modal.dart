import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/theme/velvet_colors.dart';
import '../../features/idea_vault/presentation/providers/idea_provider.dart';
import '../../features/project_tracker/presentation/providers/project_provider.dart';
import '../../features/research_tracker/presentation/providers/research_provider.dart';
import '../../features/job_tracker/presentation/providers/job_provider.dart';
import 'ios_polish_widgets.dart';
import '../features/engagement/presentation/idea_slot_machine_modal.dart';
import '../features/engagement/presentation/hyper_sprint_modal.dart';
import '../features/engagement/presentation/weekly_digest_card.dart';
import '../features/engagement/presentation/xp_provider.dart';
import '../features/engagement/data/xp_service.dart';
import '../features/streak/presentation/streak_widgets.dart';
import '../features/engagement/presentation/blinky_tamagotchi_widget.dart';

class SpotlightItem {
  final String title;
  final String subtitle;
  final String category;
  final IconData icon;
  final Color color;
  final VoidCallback onSelect;

  const SpotlightItem({
    required this.title,
    required this.subtitle,
    required this.category,
    required this.icon,
    required this.color,
    required this.onSelect,
  });
}

class AppSpotlightModal extends ConsumerStatefulWidget {
  const AppSpotlightModal({super.key});

  static void show(BuildContext context) {
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => const AppSpotlightModal(),
    );
  }

  @override
  ConsumerState<AppSpotlightModal> createState() => _AppSpotlightModalState();
}

class _AppSpotlightModalState extends ConsumerState<AppSpotlightModal> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<SpotlightItem> _buildStaticActions(BuildContext context) {
    return [
      SpotlightItem(
        title: 'Idea Slot Machine',
        subtitle: 'Spin for today\'s creative idea prompt — 1 spin per day',
        category: 'Engage',
        icon: Icons.casino_rounded,
        color: const Color(0xFF7C3AED),
        onSelect: () {
          final rootContext = Navigator.of(context, rootNavigator: true).context;
          Navigator.pop(context);
          showIdeaSlotMachine(rootContext);
        },
      ),
      SpotlightItem(
        title: 'Hyper-Sprint',
        subtitle: 'Full-screen focus timer — 3 sprints per day, gold dust on finish',
        category: 'Engage',
        icon: Icons.timer_rounded,
        color: const Color(0xFF06B6D4),
        onSelect: () {
          final rootContext = Navigator.of(context, rootNavigator: true).context;
          Navigator.pop(context);
          showHyperSprint(rootContext);
        },
      ),
      SpotlightItem(
        title: 'Weekly Digest',
        subtitle: 'Your week in numbers — ideas, research, jobs, streak',
        category: 'Engage',
        icon: Icons.bar_chart_rounded,
        color: const Color(0xFF10B981),
        onSelect: () {
          final rootContext = Navigator.of(context, rootNavigator: true).context;
          Navigator.pop(context);
          showWeeklyDigestModal(rootContext);
        },
      ),
      SpotlightItem(
        title: 'Scholar Blinky',
        subtitle: 'Mindful AI companion energy, feed/pet actions, and daily check-in',
        category: 'Engage',
        icon: Icons.smart_toy_rounded,
        color: const Color(0xFF8B5CF6),
        onSelect: () {
          final rootContext = Navigator.of(context, rootNavigator: true).context;
          Navigator.pop(context);
          showBlinkyCompanionModal(rootContext);
        },
      ),
      SpotlightItem(
        title: 'Diya Streak',
        subtitle: 'View your Indian-style streak flame — daily consistency tracker',
        category: 'Engage',
        icon: Icons.local_fire_department_rounded,
        color: const Color(0xFFFF6D00),
        onSelect: () {
          final rootContext = Navigator.of(context, rootNavigator: true).context;
          Navigator.pop(context);
          showModalBottomSheet(
            context: rootContext,
            useRootNavigator: true,
            isScrollControlled: false,
            backgroundColor: Colors.transparent,
            builder: (ctx) => const SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(16, 0, 16, 24),
                child: StreakCard(),
              ),
            ),
          );
        },
      ),
      SpotlightItem(
        title: 'Settings',
        subtitle: 'Configure Gemini, OpenAI, Claude keys, sound, and theme',
        category: 'Navigation',
        icon: Icons.settings_rounded,
        color: VelvetColors.textSecondary(context),
        onSelect: () {
          Navigator.pop(context);
          context.go('/settings');
        },
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final allActions = _buildStaticActions(context);
    final xpAsync = ref.watch(xpSnapshotProvider);

    // Also search live items
    final ideas = ref.watch(ideasStreamProvider).valueOrNull ?? [];
    final projects = ref.watch(projectsStreamProvider).valueOrNull ?? [];
    final papers = ref.watch(researchPapersStreamProvider).valueOrNull ?? [];
    final jobs = ref.watch(jobApplicationsStreamProvider).valueOrNull ?? [];

    final q = _query.trim().toLowerCase();

    // Filter static tools
    final filteredActions = allActions.where((item) {
      if (q.isEmpty) return true;
      return item.title.toLowerCase().contains(q) ||
          item.subtitle.toLowerCase().contains(q) ||
          item.category.toLowerCase().contains(q);
    }).toList();

    // Filter live items if search query is provided
    final matchedProjects = q.isEmpty
        ? []
        : projects
            .where((p) =>
                p.name.toLowerCase().contains(q) ||
                (p.description?.toLowerCase().contains(q) ?? false) ||
                (p.techStack?.toLowerCase().contains(q) ?? false))
            .take(3)
            .toList();

    final matchedPapers = q.isEmpty
        ? []
        : papers
            .where((p) =>
                p.title.toLowerCase().contains(q) ||
                (p.targetVenue?.toLowerCase().contains(q) ?? false) ||
                (p.keywords?.toLowerCase().contains(q) ?? false))
            .take(3)
            .toList();

    final matchedJobs = q.isEmpty
        ? []
        : jobs
            .where((j) =>
                j.company.toLowerCase().contains(q) ||
                j.role.toLowerCase().contains(q))
            .take(3)
            .toList();

    final matchedIdeas = q.isEmpty
        ? []
        : ideas
            .where((i) => i.content.toLowerCase().contains(q))
            .take(3)
            .toList();

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.90,
      ),
      decoration: BoxDecoration(
        color: VelvetColors.surface(context),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        border: Border(
          top: BorderSide(
            color: VelvetColors.coralPeach.withValues(alpha: 0.5),
            width: 1.5,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.3),
            blurRadius: 28,
            spreadRadius: 4,
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: SafeArea(
          child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 5,
                  decoration: BoxDecoration(
                    color: VelvetColors.border(context),
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Title & Close
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(7),
                          decoration: BoxDecoration(
                            color: VelvetColors.coralPeach.withValues(alpha: 0.18),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.search_rounded, color: VelvetColors.coralPeach, size: 20),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Spotlight Command Palette',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.syne(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                              color: VelvetColors.textPrimary(context),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close_rounded, color: VelvetColors.iconColor(context)),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Search Bar
              VSearchBar(
                controller: _searchCtrl,
                hint: 'Type a tool name, screen, or keyword...',
                cyclingHints: const [
                  'Search tools, screens, or features...',
                  'Try "Tax", "Resume", "Vault", "GitHub"...',
                  'Search "Journey Map", "Shortcuts", "Demo"...',
                  'Find any Project, Paper, Job, or Idea...',
                ],
                onChanged: (val) => setState(() => _query = val),
              ),
              const SizedBox(height: 14),

              // Results List
              Expanded(
                child: ListView(
                  physics: const BouncingScrollPhysics(),
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  children: [
                    // Live Search Hits (if typing)
                    if (matchedProjects.isNotEmpty) ...[
                      _buildSectionHeader('PROJECTS FOUND'),
                      ...matchedProjects.map(
                        (p) => _buildLiveHitTile(
                          icon: Icons.folder_rounded,
                          color: VelvetColors.coralPeach,
                          title: p.name,
                          subtitle: '${p.status} • ${p.techStack ?? ''}',
                          onTap: () {
                            Navigator.pop(context);
                            context.go('/projects/${p.id}');
                          },
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],

                    if (matchedPapers.isNotEmpty) ...[
                      _buildSectionHeader('RESEARCH PAPERS FOUND'),
                      ...matchedPapers.map(
                        (p) => _buildLiveHitTile(
                          icon: Icons.menu_book_rounded,
                          color: const Color(0xFF8B5CF6),
                          title: p.title,
                          subtitle: '${p.status} • ${p.targetVenue ?? 'arXiv'}',
                          onTap: () {
                            Navigator.pop(context);
                            context.go('/research/${p.id}');
                          },
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],

                    if (matchedJobs.isNotEmpty) ...[
                      _buildSectionHeader('JOB APPLICATIONS FOUND'),
                      ...matchedJobs.map(
                        (j) => _buildLiveHitTile(
                          icon: Icons.work_rounded,
                          color: VelvetColors.mint,
                          title: '${j.company} • ${j.role}',
                          subtitle: '${j.status} • ${j.salaryTarget ?? ''}',
                          onTap: () {
                            Navigator.pop(context);
                            context.go('/jobs/${j.id}');
                          },
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],

                    if (matchedIdeas.isNotEmpty) ...[
                      _buildSectionHeader('IDEAS FOUND'),
                      ...matchedIdeas.map(
                        (i) => _buildLiveHitTile(
                          icon: Icons.lightbulb_rounded,
                          color: Colors.amber,
                          title: i.content,
                          subtitle: i.category,
                          onTap: () {
                            Navigator.pop(context);
                            context.go('/ideas');
                          },
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],

                    // ── XP Bar ───────────────────────────────────────────
                    xpAsync.whenOrNull(
                      data: (xp) => Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: _XpBar(xp: xp),
                      ),
                    ) ?? const SizedBox.shrink(),

                    // App Features & Tools
                    _buildSectionHeader('FEATURES & TOOLS (${filteredActions.length})'),
                    ...filteredActions.map(
                      (item) => ListTile(
                        dense: true,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        leading: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: item.color.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(item.icon, color: item.color, size: 20),
                        ),
                        title: Text(
                          item.title,
                          style: GoogleFonts.syne(
                            fontSize: 13.5,
                            fontWeight: FontWeight.bold,
                            color: VelvetColors.textPrimary(context),
                          ),
                        ),
                        subtitle: Text(
                          item.subtitle,
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            color: VelvetColors.textSecondary(context),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: item.color.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            item.category,
                            style: GoogleFonts.inter(
                              fontSize: 9.5,
                              fontWeight: FontWeight.bold,
                              color: item.color,
                            ),
                          ),
                        ),
                        onTap: () {
                          HapticFeedback.lightImpact();
                          item.onSelect();
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 6, top: 12, bottom: 6),
      child: Text(
        title,
        style: GoogleFonts.syne(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.1,
          color: VelvetColors.textSecondary(context),
        ),
      ),
    );
  }

  Widget _buildLiveHitTile({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return ListTile(
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: color, size: 18),
      ),
      title: Text(
        title,
        style: GoogleFonts.syne(
          fontSize: 13,
          fontWeight: FontWeight.bold,
          color: VelvetColors.textPrimary(context),
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        subtitle,
        style: GoogleFonts.inter(fontSize: 11, color: VelvetColors.textSecondary(context)),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 12),
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
    );
  }
}

// ─── XP Bar widget ────────────────────────────────────────────────────────────

class _XpBar extends StatelessWidget {
  final XpSnapshot xp;
  const _XpBar({required this.xp});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF7C3AED).withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0xFF7C3AED).withValues(alpha: 0.2),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.shield_rounded,
                size: 16,
                color: Color(0xFF7C3AED),
              ),
              const SizedBox(width: 6),
              Text(
                'Level ${xp.level}',
                style: GoogleFonts.syne(
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                  color: const Color(0xFF7C3AED),
                ),
              ),
              const Spacer(),
              Text(
                '${xp.totalXp} XP total',
                style: GoogleFonts.inter(
                  fontSize: 11,
                  color: isDark
                      ? VelvetColors.darkTextSecondary
                      : Colors.grey.shade600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: xp.progressFraction,
              minHeight: 6,
              backgroundColor: Colors.grey.withValues(alpha: 0.2),
              valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF7C3AED)),
            ),
          ),
        ],
      ),
    );
  }
}
