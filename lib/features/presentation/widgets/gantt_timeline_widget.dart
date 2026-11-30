import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:drift/drift.dart' as drift;
import '../../../core/theme/velvet_colors.dart';
import '../../../shared_widgets/clay_card.dart';
import '../../../features/project_tracker/presentation/providers/project_provider.dart';
import '../../../features/research_tracker/presentation/providers/research_provider.dart';
import '../../../features/job_tracker/presentation/providers/job_provider.dart';
import '../../../core/database/database.dart';

class GanttTimelineWidget extends ConsumerWidget {
  const GanttTimelineWidget({super.key});

  Future<void> _rescheduleProjectDeadline(
    BuildContext context,
    WidgetRef ref,
    Project project,
  ) async {
    final newDate = await showDatePicker(
      context: context,
      initialDate: project.deadline ?? DateTime.now().add(const Duration(days: 14)),
      firstDate: DateTime.now().subtract(const Duration(days: 30)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );

    if (newDate != null) {
      final repo = ref.read(projectRepositoryProvider);
      await repo.updateProject(
        project.copyWith(
          deadline: drift.Value(newDate),
        ),
      );
      ref.invalidate(projectsStreamProvider);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final projectsAsync = ref.watch(projectsStreamProvider);
    final papersAsync = ref.watch(researchPapersStreamProvider);
    final jobsAsync = ref.watch(jobApplicationsStreamProvider);

    final textPrimary = VelvetColors.textPrimary(context);
    final textSecondary = VelvetColors.textSecondary(context);
    final border = VelvetColors.border(context);

    return ClayCard(
      color: VelvetColors.cardSurface(context),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: VelvetColors.coralPeach.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.view_timeline_rounded,
                  color: VelvetColors.coralPeach,
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Roadmap & Deadlines',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: textPrimary,
                      ),
                    ),
                    Text(
                      'Tap any project bar to reschedule its target date',
                      style: TextStyle(
                        fontSize: 10.5,
                        color: textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Project Sprints Gantt Bars
          projectsAsync.when(
            data: (projects) {
              if (projects.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    'No active projects yet. Add one above to see your timeline.',
                    style: TextStyle(fontSize: 11.5, color: textSecondary),
                  ),
                );
              }
              final now = DateTime.now();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _SectionLabel(
                    label: 'PROJECT SPRINTS',
                    color: VelvetColors.coralPeach,
                  ),
                  const SizedBox(height: 8),
                  ...projects.take(5).map((p) {
                    final deadline = p.deadline ?? p.createdAt.add(const Duration(days: 30));
                    final totalSpan = deadline.difference(p.createdAt).inDays.clamp(1, 365);
                    final elapsed = now.difference(p.createdAt).inDays.clamp(0, totalSpan);
                    final progressFraction = (elapsed / totalSpan).clamp(0.08, 1.0);
                    final daysLeft = deadline.difference(now).inDays;

                    Color statusColor = VelvetColors.mint;
                    String dueLabel = '${daysLeft}d left';
                    if (daysLeft < 0) {
                      statusColor = const Color(0xFFEF4444);
                      dueLabel = 'Overdue ${daysLeft.abs()}d';
                    } else if (daysLeft <= 5) {
                      statusColor = VelvetColors.vedicGold;
                      dueLabel = daysLeft == 0 ? 'Due today' : '${daysLeft}d left';
                    }

                    final dateStr = DateFormat('MMM dd').format(deadline);

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: InkWell(
                        onTap: () => _rescheduleProjectDeadline(context, ref, p),
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: VelvetColors.surface(context),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: border),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      p.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: textPrimary,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: statusColor.withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      '${p.status} · $dueLabel',
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w700,
                                        color: statusColor,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Icon(
                                    Icons.edit_calendar_rounded,
                                    size: 14,
                                    color: textSecondary,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              LayoutBuilder(
                                builder: (context, constraints) {
                                  final barWidth = constraints.maxWidth * progressFraction;
                                  return Stack(
                                    children: [
                                      Container(
                                        height: 8,
                                        width: constraints.maxWidth,
                                        decoration: BoxDecoration(
                                          color: border.withValues(alpha: 0.6),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                      ),
                                      AnimatedContainer(
                                        duration: const Duration(milliseconds: 280),
                                        height: 8,
                                        width: barWidth,
                                        decoration: BoxDecoration(
                                          color: statusColor,
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                      ),
                                    ],
                                  );
                                },
                              ),
                              const SizedBox(height: 5),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'Started ${DateFormat('MMM dd').format(p.createdAt)}',
                                    style: TextStyle(fontSize: 9.5, color: textSecondary),
                                  ),
                                  Text(
                                    'Target $dateStr',
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w600,
                                      color: textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
                ],
              );
            },
            loading: () => const SizedBox.shrink(),
            error: (_, __) => const SizedBox.shrink(),
          ),

          // Research Submission Milestones
          papersAsync.when(
            data: (papers) {
              final withDeadlines = papers.where((p) => p.submissionDeadline != null).toList();
              if (withDeadlines.isEmpty) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _SectionLabel(
                      label: 'RESEARCH MILESTONES',
                      color: VelvetColors.periwinkle,
                    ),
                    const SizedBox(height: 6),
                    ...withDeadlines.take(3).map((p) {
                      final dateStr = DateFormat('MMM dd, yyyy').format(p.submissionDeadline!);
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            const Icon(Icons.event_note_rounded, size: 15, color: VelvetColors.periwinkle),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                p.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: textPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: VelvetColors.periwinkle.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                dateStr,
                                style: const TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w700,
                                  color: VelvetColors.periwinkle,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ),
              );
            },
            loading: () => const SizedBox.shrink(),
            error: (_, __) => const SizedBox.shrink(),
          ),

          // Job Follow-ups Milestones
          jobsAsync.when(
            data: (jobs) {
              final withFollowups = jobs.where((j) => j.followUpDate != null).toList();
              if (withFollowups.isEmpty) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _SectionLabel(
                      label: 'JOB FOLLOW-UPS',
                      color: VelvetColors.mint,
                    ),
                    const SizedBox(height: 6),
                    ...withFollowups.take(3).map((j) {
                      final dateStr = DateFormat('MMM dd').format(j.followUpDate!);
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            const Icon(Icons.alarm_rounded, size: 15, color: VelvetColors.mint),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '${j.role} at ${j.company}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: textPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: VelvetColors.mint.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                dateStr,
                                style: const TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w700,
                                  color: VelvetColors.mint,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ),
              );
            },
            loading: () => const SizedBox.shrink(),
            error: (_, __) => const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String label;
  final Color color;

  const _SectionLabel({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: TextStyle(
        fontSize: 9.5,
        fontWeight: FontWeight.w800,
        color: color,
        letterSpacing: 1.0,
      ),
    );
  }
}
