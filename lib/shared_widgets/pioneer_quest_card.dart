import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/velvet_colors.dart';
import '../../features/idea_vault/presentation/providers/idea_provider.dart';
import '../../features/project_tracker/presentation/providers/project_provider.dart';
import '../../features/research_tracker/presentation/providers/research_provider.dart';
import '../../features/job_tracker/presentation/providers/job_provider.dart';

class PioneerQuestCard extends ConsumerStatefulWidget {
  const PioneerQuestCard({super.key});

  @override
  ConsumerState<PioneerQuestCard> createState() => _PioneerQuestCardState();
}

class _PioneerQuestCardState extends ConsumerState<PioneerQuestCard> {
  bool _isCollapsed = false;

  @override
  Widget build(BuildContext context) {
    final ideasCount = ref.watch(ideasStreamProvider).valueOrNull?.length ?? 0;
    final projectsCount = ref.watch(projectsStreamProvider).valueOrNull?.length ?? 0;
    final papersCount = ref.watch(researchPapersStreamProvider).valueOrNull?.length ?? 0;
    final jobsCount = ref.watch(jobApplicationsStreamProvider).valueOrNull?.length ?? 0;

    final hasIdea = ideasCount > 0;
    final hasProject = projectsCount > 0;
    final hasPaper = papersCount > 0;
    final hasJob = jobsCount > 0;

    // 4 primary workflow pillars
    int completedCount = 0;
    if (hasIdea) completedCount++;
    if (hasProject) completedCount++;
    if (hasPaper) completedCount++;
    if (hasJob) completedCount++;

    final progress = completedCount / 4.0;
    final isAllDone = completedCount == 4;
    if (isAllDone) return const SizedBox.shrink();

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            VelvetColors.coralPeach.withValues(alpha: 0.12),
            VelvetColors.periwinkle.withValues(alpha: 0.12),
            VelvetColors.surface(context),
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isAllDone
              ? VelvetColors.mint.withValues(alpha: 0.6)
              : VelvetColors.coralPeach.withValues(alpha: 0.35),
          width: 1.3,
        ),
        boxShadow: [
          BoxShadow(
            color: (isAllDone ? VelvetColors.mint : VelvetColors.coralPeach).withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header Row
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: (isAllDone ? VelvetColors.mint : VelvetColors.coralPeach).withValues(alpha: 0.2),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    isAllDone ? Icons.military_tech_rounded : Icons.explore_rounded,
                    color: isAllDone ? VelvetColors.mint : VelvetColors.coralPeach,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isAllDone ?'Pioneer Master Achieved!' : 'Pioneer Onboarding Quest',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: VelvetColors.textPrimary(context),
                        ),
                      ),
                      Text(
                        isAllDone
                            ? 'All 4 sovereign workflows active'
                            : '$completedCount of 4 Workflows Mastered (${(progress * 100).toInt()}%)',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: isAllDone ? VelvetColors.mint : VelvetColors.textSecondary(context),
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: Icon(
                    _isCollapsed ? Icons.keyboard_arrow_down_rounded : Icons.keyboard_arrow_up_rounded,
                    color: VelvetColors.iconColor(context),
                    size: 20,
                  ),
                  onPressed: () => setState(() => _isCollapsed = !_isCollapsed),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Progress Bar
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 6,
                backgroundColor: VelvetColors.border(context),
                valueColor: AlwaysStoppedAnimation<Color>(
                  isAllDone ? VelvetColors.mint : VelvetColors.coralPeach,
                ),
              ),
            ),

            if (!_isCollapsed) ...[
              const SizedBox(height: 14),
              _buildQuestStep(
                context,
                title: 'Capture your first raw thought',
                isDone: hasIdea,
                hint: 'Use Quick Capture or Voice Note in Idea Vault',
                icon: Icons.lightbulb_outline_rounded,
                onTap: () => context.go('/ideas'),
              ),
              _buildQuestStep(
                context,
                title: 'Blueprint a software project',
                isDone: hasProject,
                hint: 'Generate stack with AI Architect or link GitHub',
                icon: Icons.code_rounded,
                onTap: () => context.go('/projects'),
              ),
              _buildQuestStep(
                context,
                title: 'Log an academic research paper',
                isDone: hasPaper,
                hint: 'Add arXiv/SSRN draft & inspect PDF summary',
                icon: Icons.menu_book_rounded,
                onTap: () => context.go('/research'),
              ),
              _buildQuestStep(
                context,
                title: 'Model a career target & salary',
                isDone: hasJob,
                hint: 'Track an application & test LPA Tax Calculator',
                icon: Icons.work_outline_rounded,
                onTap: () => context.go('/jobs'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildQuestStep(
    BuildContext context, {
    required String title,
    required bool isDone,
    required String hint,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5.0, horizontal: 4.0),
        child: Row(
          children: [
            Icon(
              isDone ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
              size: 16,
              color: isDone ? VelvetColors.mint : VelvetColors.textSecondary(context),
            ),
            const SizedBox(width: 8),
            Icon(icon, size: 15, color: VelvetColors.textSecondary(context)),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      decoration: isDone ? TextDecoration.lineThrough : null,
                      color: isDone
                          ? VelvetColors.textSecondary(context)
                          : VelvetColors.textPrimary(context),
                    ),
                  ),
                  if (!isDone)
                    Text(
                      hint,
                      style: TextStyle(
                        fontSize: 10,
                        color: VelvetColors.textSecondary(context),
                      ),
                    ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 16,
              color: VelvetColors.textSecondary(context).withValues(alpha: 0.6),
            ),
          ],
        ),
      ),
    );
  }
}
