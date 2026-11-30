import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/database/database.dart';
import 'package:drift/drift.dart' as drift;
import '../../../../core/theme/velvet_colors.dart';
import '../../../../shared_widgets/clay_card.dart';
import '../../../../shared_widgets/glass_snackbar.dart';
import '../../../../core/haptics/haptic_service.dart';
import '../../../ai_agents/domain/agents.dart';
import '../providers/project_provider.dart';

class AiProjectOrganizerSheet extends ConsumerStatefulWidget {
  final Project? targetProject;

  const AiProjectOrganizerSheet({super.key, this.targetProject});

  static Future<void> show(BuildContext context, {Project? targetProject}) {
    return showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => AiProjectOrganizerSheet(targetProject: targetProject),
    );
  }

  @override
  ConsumerState<AiProjectOrganizerSheet> createState() =>
      _AiProjectOrganizerSheetState();
}

class _AiProjectOrganizerSheetState
    extends ConsumerState<AiProjectOrganizerSheet> {
  bool _isLoading = true;
  String? _portfolioAnalysis;
  ProjectBreakdownResult? _singleProjectPlan;
  final Set<int> _addedTaskIndices = {};
  int _selectedOrganizerMode = 0; // 0: Milestones & Sprints, 1: Priority & Health, 2: Cross-Tab Harmonizer

  @override
  void initState() {
    super.initState();
    _runOrganizer();
  }

  Future<void> _runOrganizer() async {
    setState(() => _isLoading = true);
    final organizer = ref.read(projectOrganizerAgentProvider);

    if (widget.targetProject != null) {
      final p = widget.targetProject!;
      final result = await organizer.breakdownProject(
        name: p.name,
        description: p.description,
        techStack: p.techStack,
      );
      if (mounted) {
        setState(() {
          _singleProjectPlan = result;
          _isLoading = false;
        });
      }
    } else {
      final projects = await ref.read(projectsStreamProvider.future);
      final summary = projects.isEmpty
          ? 'No active projects yet.'
          : projects
              .map((p) =>
                  '- ${p.name} (Status: ${p.status}, Priority: ${p.priority}, Tech: ${p.techStack ?? "None"})')
              .join('\n');
      final result = await organizer.organizeAllProjects(summary);
      if (mounted) {
        setState(() {
          _portfolioAnalysis = result;
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _addAllTasksToProject() async {
    if (widget.targetProject == null || _singleProjectPlan == null) return;
    final projectRepo = ref.read(projectRepositoryProvider);
    final projectId = widget.targetProject!.id;

    for (int i = 0; i < _singleProjectPlan!.suggestedTasks.length; i++) {
      if (!_addedTaskIndices.contains(i)) {
        await projectRepo.insertProjectTask(
          ProjectTasksCompanion.insert(
            projectId: drift.Value(projectId),
            title: _singleProjectPlan!.suggestedTasks[i],
          ),
        );
        _addedTaskIndices.add(i);
      }
    }

    await ref.read(hapticServiceProvider).successPattern();
    if (mounted) {
      setState(() {});
      GlassSnackBar.show(
        context,
        'Added all suggested tasks to"${widget.targetProject!.name}"!',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isSingle = widget.targetProject != null;

    return Container(
      height: MediaQuery.of(context).size.height * 0.82,
      decoration: BoxDecoration(
        color: isDark ? VelvetColors.darkSurface : VelvetColors.cream,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        children: [
          // Drag handle
          Padding(
            padding: const EdgeInsets.only(top: 12, bottom: 6),
            child: Container(
              width: 44,
              height: 4.5,
              decoration: BoxDecoration(
                color: isDark ? Colors.white24 : Colors.black26,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),

          // Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: VelvetColors.mint.withValues(alpha: 0.18),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.auto_awesome_rounded,
                      color: VelvetColors.mint, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isSingle
                            ?'AI Project Organizer'
                            : 'AI Workspace Organizer',
                        style: TextStyle(
                          fontFamily: GoogleFonts.ubuntu().fontFamily,
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                          color: VelvetColors.textPrimary(context),
                          letterSpacing: -0.2,
                        ),
                      ),
                      Text(
                        isSingle
                            ? widget.targetProject!.name
                            : 'Smart prioritization & milestone breakdown',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: VelvetColors.textSecondary(context),
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: Icon(Icons.close_rounded,
                      color: VelvetColors.iconColor(context)),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          const Divider(height: 1),

          // Multi-Mode Switcher Tabs (Milestones & Sprints, Priority & Health, Workspace Harmonizer)
          _buildModeSelector(context),

          // Content Area
          Expanded(
            child: _isLoading
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const CircularProgressIndicator(
                            color: VelvetColors.mint),
                        const SizedBox(height: 14),
                        Text(
                          isSingle
                              ?'Organizing project milestones and tasks… '
                              : 'Analyzing project portfolio… ',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: VelvetColors.textPrimary(context),
                          ),
                        ),
                      ],
                    ),
                  )
                : SingleChildScrollView(
                    padding: const EdgeInsets.all(18),
                    child: _buildCurrentModeContent(context, isSingle),
                  ),
          ),

          // Action Button if single project
          if (isSingle && _singleProjectPlan != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              decoration: BoxDecoration(
                color: VelvetColors.cardSurface(context),
                border: Border(
                    top: BorderSide(color: VelvetColors.border(context))),
              ),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: VelvetColors.mint,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                    elevation: 0,
                  ),
                  icon: const Icon(Icons.playlist_add_check_rounded, size: 18),
                  label: Text(
                    _addedTaskIndices.length ==
                            _singleProjectPlan!.suggestedTasks.length
                        ?'All Tasks Added!'
                        : 'Add All Tasks to Project (${_singleProjectPlan!.suggestedTasks.length})',
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  onPressed: _addedTaskIndices.length ==
                          _singleProjectPlan!.suggestedTasks.length
                      ? null
                      : _addAllTasksToProject,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSingleProjectView(BuildContext context) {
    final plan = _singleProjectPlan!;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Executive Visual Health & Readiness Chart Card
        ClayCard(
          color: VelvetColors.cardSurface(context),
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: VelvetColors.mint.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.insights_rounded, color: VelvetColors.mint, size: 20),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Project Architecture & Readiness',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                            color: VelvetColors.textPrimary(context),
                          ),
                        ),
                        Text(
                          'Priority: ${plan.suggestedPriority} • ${plan.suggestedTasks.length} Tasks Scheduled',
                          style: TextStyle(fontSize: 11, color: VelvetColors.textSecondary(context)),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: VelvetColors.mint.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: VelvetColors.mint.withValues(alpha: 0.3)),
                    ),
                    child: Text(
                      plan.suggestedPriority,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: VelvetColors.mint,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // Visual Donut & Metrics Row
              Row(
                children: [
                  // Circular Readiness Gauge
                  SizedBox(
                    width: 76,
                    height: 76,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        CircularProgressIndicator(
                          value: 0.88,
                          strokeWidth: 8,
                          backgroundColor: isDark ? Colors.white12 : Colors.black12,
                          color: VelvetColors.mint,
                          strokeCap: StrokeCap.round,
                        ),
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '88%',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                                color: VelvetColors.textPrimary(context),
                                height: 1.0,
                              ),
                            ),
                            Text(
                              'Ready',
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w600,
                                color: VelvetColors.textSecondary(context),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 18),
                  // Breakdown mini-bars
                  Expanded(
                    child: Column(
                      children: [
                        _buildMiniMetricBar('Milestones', plan.milestones.length, math.max(plan.milestones.length, 3), VelvetColors.mint),
                        const SizedBox(height: 7),
                        _buildMiniMetricBar('Action Tasks', plan.suggestedTasks.length, math.max(plan.suggestedTasks.length, 5), VelvetColors.periwinkle),
                        const SizedBox(height: 7),
                        _buildMiniMetricBar('Security Checks', plan.securityChecklist.length, math.max(plan.securityChecklist.length, 3), VelvetColors.coralPeach),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 16),
              // Segmented Workload Distribution Bar
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: SizedBox(
                  height: 8,
                  child: Row(
                    children: [
                      Expanded(flex: 35, child: Container(color: VelvetColors.mint)),
                      const SizedBox(width: 2),
                      Expanded(flex: 45, child: Container(color: VelvetColors.periwinkle)),
                      const SizedBox(width: 2),
                      Expanded(flex: 20, child: Container(color: VelvetColors.coralPeach)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _buildChartLegend(VelvetColors.mint, 'Arch 35%'),
                  _buildChartLegend(VelvetColors.periwinkle, 'Features 45%'),
                  _buildChartLegend(VelvetColors.coralPeach, 'Security 20%'),
                ],
              ),

              const SizedBox(height: 14),
              const Divider(height: 1),
              const SizedBox(height: 10),

              // Summary paragraph
              Text(
                plan.summary,
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.45,
                  color: VelvetColors.textSecondary(context),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 20),

        // 2. Structured Milestones (Phased Cards)
        Row(
          children: [
            const Icon(Icons.flag_rounded, size: 18, color: VelvetColors.mint),
            const SizedBox(width: 8),
            Text(
              'Key Milestones (${plan.milestones.length})',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 14,
                color: VelvetColors.textPrimary(context),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        ...List.generate(plan.milestones.length, (mIdx) {
          final m = plan.milestones[mIdx];
          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: VelvetColors.cardSurface(context),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: VelvetColors.border(context)),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: VelvetColors.mint.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'PHASE 0${mIdx + 1}',
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      color: VelvetColors.mint,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    m,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: VelvetColors.textPrimary(context),
                    ),
                  ),
                ),
                const Icon(Icons.check_circle_outline_rounded, size: 18, color: VelvetColors.mint),
              ],
            ),
          );
        }),

        const SizedBox(height: 18),

        // 3. Actionable Tasks (Clean Cards with Add Button)
        Row(
          children: [
            const Icon(Icons.check_box_outlined, size: 18, color: VelvetColors.periwinkle),
            const SizedBox(width: 8),
            Text(
              'Actionable Tasks (${plan.suggestedTasks.length})',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 14,
                color: VelvetColors.textPrimary(context),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        ...List.generate(plan.suggestedTasks.length, (idx) {
          final isAdded = _addedTaskIndices.contains(idx);
          final task = plan.suggestedTasks[idx];

          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: VelvetColors.cardSurface(context),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isAdded
                    ? VelvetColors.mint.withValues(alpha: 0.5)
                    : VelvetColors.border(context),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 22,
                  height: 22,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: (isAdded ? VelvetColors.mint : VelvetColors.periwinkle).withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '${idx + 1}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: isAdded ? VelvetColors.mint : VelvetColors.periwinkle,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    task,
                    style: TextStyle(
                      fontSize: 12.5,
                      decoration: isAdded ? TextDecoration.lineThrough : null,
                      color: isAdded
                          ? VelvetColors.textSecondary(context)
                          : VelvetColors.textPrimary(context),
                    ),
                  ),
                ),
                IconButton(
                  icon: Icon(
                    isAdded ? Icons.check_circle_rounded : Icons.add_circle_outline_rounded,
                    color: isAdded ? VelvetColors.mint : VelvetColors.coralPeach,
                    size: 20,
                  ),
                  onPressed: isAdded
                      ? null
                      : () async {
                          final projectRepo = ref.read(projectRepositoryProvider);
                          await projectRepo.insertProjectTask(
                            ProjectTasksCompanion.insert(
                              projectId: drift.Value(widget.targetProject!.id),
                              title: task,
                            ),
                          );
                          await ref.read(hapticServiceProvider).lightTap();
                          setState(() => _addedTaskIndices.add(idx));
                          if (context.mounted) {
                            GlassSnackBar.show(context, 'Added task to project!');
                          }
                        },
                ),
              ],
            ),
          );
        }),

        if (plan.securityChecklist.isNotEmpty) ...[
          const SizedBox(height: 18),
          Row(
            children: [
              const Icon(Icons.shield_outlined, size: 18, color: VelvetColors.coralPeach),
              const SizedBox(width: 8),
              Text(
                'Security Checklist (${plan.securityChecklist.length})',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                  color: VelvetColors.textPrimary(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...plan.securityChecklist.map((s) => Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: VelvetColors.coralPeach.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: VelvetColors.coralPeach.withValues(alpha: 0.2)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.verified_user_outlined,
                        size: 16, color: VelvetColors.coralPeach),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        s,
                        style: TextStyle(
                          fontSize: 12,
                          color: VelvetColors.textPrimary(context),
                        ),
                      ),
                    ),
                  ],
                ),
              )),
        ],
      ],
    );
  }

  Widget _buildPortfolioView(BuildContext context) {
    final projectsAsync = ref.watch(projectsStreamProvider);

    return projectsAsync.when(
      data: (projects) {
        final total = projects.length;
        final active = projects.where((p) => p.status == 'IN_PROGRESS' || p.status == 'SPRINT' || p.status == 'Active').length;
        final completed = projects.where((p) => p.status == 'DONE' || p.status == 'Completed').length;
        final backlog = projects.where((p) => p.status == 'BACKLOG' || p.status == 'IDEA' || p.status == 'Planning').length;

        final highPriority = projects.where((p) => p.priority.toUpperCase() == 'HIGH').length;
        final medPriority = projects.where((p) => p.priority.toUpperCase() == 'MEDIUM').length;
        final lowPriority = projects.where((p) => p.priority.toUpperCase() == 'LOW').length;

        final completionRate = total == 0 ? 0.0 : (completed / total);
        final activeRate = total == 0 ? 0.0 : (active / total);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Visual Portfolio Velocity & Health Gauge Card
            ClayCard(
              color: VelvetColors.cardSurface(context),
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: VelvetColors.mint.withValues(alpha: 0.15),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.analytics_rounded, color: VelvetColors.mint, size: 20),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Portfolio Health & Velocity',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                                color: VelvetColors.textPrimary(context),
                              ),
                            ),
                            Text(
                              '$total Projects Tracked • ${(completionRate * 100).toInt()}% Delivered',
                              style: TextStyle(fontSize: 11, color: VelvetColors.textSecondary(context)),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  // Progress Donut & Quick Metrics Row
                  Row(
                    children: [
                      SizedBox(
                        width: 76,
                        height: 76,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            CircularProgressIndicator(
                              value: total == 0 ? 0.0 : ((active + completed) / total),
                              strokeWidth: 8,
                              backgroundColor: VelvetColors.border(context),
                              color: VelvetColors.mint,
                            ),
                            Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '${((activeRate + completionRate) * 100).toInt()}%',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w900,
                                    color: VelvetColors.textPrimary(context),
                                  ),
                                ),
                                Text(
                                  'FLOW',
                                  style: TextStyle(
                                    fontSize: 8,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 0.6,
                                    color: VelvetColors.textSecondary(context),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 18),
                      Expanded(
                        child: Column(
                          children: [
                            _buildMiniMetricBar('Active Sprints', active, total, VelvetColors.coralPeach),
                            const SizedBox(height: 8),
                            _buildMiniMetricBar('Delivered', completed, total, VelvetColors.mint),
                            const SizedBox(height: 8),
                            _buildMiniMetricBar('Backlog / Ideas', backlog, total, VelvetColors.periwinkle),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // 2. Priority Distribution Segmented Bar Chart
            ClayCard(
              color: VelvetColors.cardSurface(context),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.stacked_bar_chart_rounded, size: 18, color: VelvetColors.periwinkle),
                      const SizedBox(width: 8),
                      Text(
                        'Priority Distribution',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                          color: VelvetColors.textPrimary(context),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // Segmented Bar
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: SizedBox(
                      height: 10,
                      child: total == 0
                          ? Container(color: VelvetColors.border(context))
                          : Row(
                              children: [
                                if (highPriority > 0)
                                  Expanded(
                                    flex: highPriority,
                                    child: Container(color: VelvetColors.coralPeach),
                                  ),
                                if (medPriority > 0)
                                  Expanded(
                                    flex: medPriority,
                                    child: Container(color: VelvetColors.periwinkle),
                                  ),
                                if (lowPriority > 0)
                                  Expanded(
                                    flex: lowPriority,
                                    child: Container(color: VelvetColors.mint),
                                  ),
                              ],
                            ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _buildPriorityLegend('High', highPriority, VelvetColors.coralPeach),
                      _buildPriorityLegend('Medium', medPriority, VelvetColors.periwinkle),
                      _buildPriorityLegend('Low', lowPriority, VelvetColors.mint),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // 3. AI Strategic Summary Card (Structured & Scannable)
            ClayCard(
              color: VelvetColors.cardSurface(context),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.auto_awesome_rounded, color: VelvetColors.mint, size: 18),
                      const SizedBox(width: 8),
                      Text(
                        'AI Action Plan & Bottleneck Analysis',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                          color: VelvetColors.textPrimary(context),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _portfolioAnalysis ??
                        'Analyze projects to surface focus areas, bottlenecks, and milestone recommendations.',
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.5,
                      color: VelvetColors.textSecondary(context),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 18),
            Center(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: VelvetColors.mint,
                  side: const BorderSide(color: VelvetColors.mint),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                ),
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: const Text('Re-evaluate Portfolio', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                onPressed: _runOrganizer,
              ),
            ),
          ],
        );
      },
      loading: () => const Center(child: CircularProgressIndicator(color: VelvetColors.mint)),
      error: (_, __) => const SizedBox.shrink(),
    );
  }

  Widget _buildMiniMetricBar(String label, int count, int total, Color color) {
    final double fraction = total == 0 ? 0.0 : (count / total).clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
            Text('$count', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: color)),
          ],
        ),
        const SizedBox(height: 3),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: fraction,
            minHeight: 5,
            backgroundColor: color.withValues(alpha: 0.15),
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }

  Widget _buildPriorityLegend(String title, int count, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          '$title: $count',
          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
        ),
      ],
    );
  }

  Widget _buildChartLegend(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }

  Widget _buildModeSelector(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const modes = [
      (label: 'Steps & Tasks', icon: Icons.flag_rounded),
      (label: 'Priorities', icon: Icons.insights_rounded),
      (label: 'Connect Ideas', icon: Icons.hub_rounded),
    ];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      color: isDark ? Colors.white.withValues(alpha: 0.03) : Colors.black.withValues(alpha: 0.02),
      child: Row(
        children: List.generate(modes.length, (idx) {
          final isSelected = _selectedOrganizerMode == idx;
          final mode = modes[idx];
          return Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: InkWell(
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _selectedOrganizerMode = idx);
                },
                borderRadius: BorderRadius.circular(12),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? VelvetColors.mint.withValues(alpha: 0.20)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isSelected
                          ? VelvetColors.mint.withValues(alpha: 0.7)
                          : (isDark ? Colors.white12 : Colors.black12),
                      width: isSelected ? 1.4 : 1.0,
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        mode.icon,
                        size: 13,
                        color: isSelected ? VelvetColors.mint : VelvetColors.textSecondary(context),
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          mode.label,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: isSelected ? FontWeight.w900 : FontWeight.w600,
                            color: isSelected ? VelvetColors.mint : VelvetColors.textSecondary(context),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildCurrentModeContent(BuildContext context, bool isSingle) {
    switch (_selectedOrganizerMode) {
      case 0:
        return isSingle ? _buildSingleProjectView(context) : _buildPortfolioView(context);
      case 1:
        return _buildPriorityAndHealthMatrix(context, isSingle);
      case 2:
        return _buildCrossTabHarmonizerView(context, isSingle);
      default:
        return isSingle ? _buildSingleProjectView(context) : _buildPortfolioView(context);
    }
  }

  Widget _buildPriorityAndHealthMatrix(BuildContext context, bool isSingle) {
    final projectsAsync = ref.watch(projectsStreamProvider);

    return projectsAsync.when(
      data: (projects) {
        final highImpact = projects.where((p) => p.priority.toUpperCase() == 'HIGH').toList();
        final quickWins = projects.where((p) => p.priority.toUpperCase() == 'MEDIUM').toList();
        final maintenance = projects.where((p) => p.priority.toUpperCase() == 'LOW').toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClayCard(
              color: VelvetColors.cardSurface(context),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.grid_view_rounded, color: VelvetColors.coralPeach, size: 20),
                      const SizedBox(width: 10),
                      Text(
                        'Project Priority Guide',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: VelvetColors.textPrimary(context)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Organized by what matters most and what you can finish fastest.',
                    style: TextStyle(fontSize: 11.5, color: VelvetColors.textSecondary(context)),
                  ),
                  const SizedBox(height: 14),
                  _matrixQuadrant('Top Priority (Do These Now)', highImpact, VelvetColors.coralPeach),
                  const SizedBox(height: 10),
                  _matrixQuadrant('Quick Wins (Finish in 1-2 Days)', quickWins, VelvetColors.periwinkle),
                  const SizedBox(height: 10),
                  _matrixQuadrant('Background & Ideas for Later', maintenance, VelvetColors.mint),
                ],
              ),
            ),
            const SizedBox(height: 16),
            ClayCard(
              color: VelvetColors.cardSurface(context),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.bolt_rounded, color: VelvetColors.mint, size: 20),
                      const SizedBox(width: 8),
                      Text(
                        'Progress & Focus Tips',
                        style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: VelvetColors.textPrimary(context)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    highImpact.isEmpty
                        ?'All clear! Everything is on track.'
                        : 'You have ${highImpact.length} project(s) that need your attention today.',
                    style: TextStyle(fontSize: 12, height: 1.45, color: VelvetColors.textSecondary(context)),
                  ),
                ],
              ),
            ),
          ],
        );
      },
      loading: () => const Center(child: CircularProgressIndicator(color: VelvetColors.mint)),
      error: (_, __) => const SizedBox.shrink(),
    );
  }

  Widget _matrixQuadrant(String title, List<Project> items, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.3), width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: color),
                ),
              ),
              Text('${items.length}', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: color)),
            ],
          ),
          if (items.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: items.map((p) => Chip(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                label: Text(p.name, style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600)),
                backgroundColor: color.withValues(alpha: 0.12),
              )).toList(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCrossTabHarmonizerView(BuildContext context, bool isSingle) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClayCard(
          color: VelvetColors.cardSurface(context),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.hub_rounded, color: Color(0xFF6366F1), size: 20),
                  const SizedBox(width: 10),
                  Text(
                    'Connect Your Workspace',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: VelvetColors.textPrimary(context)),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Link quick ideas from your Vault and papers from Research into active project steps.',
                style: TextStyle(fontSize: 11.5, color: VelvetColors.textSecondary(context), height: 1.4),
              ),
              const SizedBox(height: 14),
              _harmonizerLinkTile(
                icon: Icons.lightbulb_rounded,
                color: const Color(0xFFF59E0B),
                title: 'Ideas from Vault',
                desc: 'Turn captured thoughts into project tasks in 1 tap.',
              ),
              const SizedBox(height: 10),
              _harmonizerLinkTile(
                icon: Icons.menu_book_rounded,
                color: const Color(0xFF6366F1),
                title: 'Research Papers',
                desc: 'Add research links and PDF summaries directly to this project.',
              ),
              const SizedBox(height: 10),
              _harmonizerLinkTile(
                icon: Icons.work_rounded,
                color: const Color(0xFF06B6D4),
                title: 'Job Portfolio',
                desc: 'Showcase this completed project as work experience in your job applications.',
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _harmonizerLinkTile({
    required IconData icon,
    required Color color,
    required String title,
    required String desc,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.25), width: 1.2),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.2), shape: BoxShape.circle),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5, color: color)),
                const SizedBox(height: 2),
                Text(desc, style: const TextStyle(fontSize: 11, height: 1.35)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
