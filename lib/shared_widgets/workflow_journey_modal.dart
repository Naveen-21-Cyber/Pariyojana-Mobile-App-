import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/velvet_colors.dart';
import 'professional_icon.dart';

class WorkflowJourneyModal extends StatelessWidget {
  const WorkflowJourneyModal({super.key});

  static void show(BuildContext context) {
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => const WorkflowJourneyModal(),
    );
  }

  @override
  Widget build(BuildContext context) {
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
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 24,
            spreadRadius: 4,
          ),
        ],
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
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
                const SizedBox(height: 16),

                // Header
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: VelvetColors.coralPeach.withValues(alpha: 0.18),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.alt_route_rounded,
                            color: VelvetColors.coralPeach,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Pariyojana Lifecycle Map',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: VelvetColors.textPrimary(context),
                              ),
                            ),
                            Text(
                              'How all four sovereign pillars connect',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: VelvetColors.textSecondary(context),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    IconButton(
                      icon: Icon(Icons.close_rounded, color: VelvetColors.iconColor(context)),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
                const SizedBox(height: 18),

                // Subtitle explanation card
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: VelvetColors.cardSurface(context),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: VelvetColors.border(context)),
                  ),
                  child: Text(
                    'Pariyojana is designed as a continuous flywheel: raw inspiration transforms into working code, validates through academic rigor, and closes as career leverage.',
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.45,
                      color: VelvetColors.textSecondary(context),
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: 20),

                // Step 1: Idea Vault
                _buildJourneyNode(
                  context,
                  stepNumber: '01',
                  emoji: 'IDEA',
                  title: 'Idea Vault & Ephemeral Thoughts',
                  subtitle: 'Quick capture thoughts via voice memo or Quick Settings tile.',
                  accentColor: VelvetColors.coralPeach,
                  bullets: [
                    'Offline zero-knowledge local storage',
                    'Real-time voice note transcription',
                    'AI automatic categorization & tagging',
                  ],
                  actionLabel: 'Open Idea Vault →',
                  onTapAction: () {
                    Navigator.pop(context);
                    context.go('/ideas');
                  },
                ),

                _buildConnector(context, 'Promote to Project or Paper Draft'),

                // Step 2: Project Tracker
                _buildJourneyNode(
                  context,
                  stepNumber: '02',
                  emoji: '•',
                  title: 'Project Tracker & Scrum Engine',
                  subtitle: 'Turn thoughts into software architecture and milestone deliverables.',
                  accentColor: VelvetColors.periwinkle,
                  bullets: [
                    'Scrum lifecycle (Backlog → Sprint → QA → Deployed)',
                    'AI Project Architect & Stack compatibility score',
                    'GitHub PAT integration & auto-repo creation',
                  ],
                  actionLabel: 'Open Project Tracker →',
                  onTapAction: () {
                    Navigator.pop(context);
                    context.go('/projects');
                  },
                ),

                _buildConnector(context, 'Extract Novel Proofs & Benchmarks'),

                // Step 3: Research Tracker
                _buildJourneyNode(
                  context,
                  stepNumber: '03',
                  emoji: '•',
                  title: 'Research Tracker & Academic Rigor',
                  subtitle: 'Document novel discoveries, track arXiv preprints & citations.',
                  accentColor: const Color(0xFF8B5CF6),
                  bullets: [
                    'Review pipeline (Draft → SSRN → Review → Published)',
                    'AI PDF Summarizer for contributions & methodology',
                    'Interactive PDF Viewer & highlight annotation',
                  ],
                  actionLabel: 'Open Research Tracker →',
                  onTapAction: () {
                    Navigator.pop(context);
                    context.go('/research');
                  },
                ),

                _buildConnector(context, 'Bundle Code & Papers into Career Leverage'),

                // Step 4: Job Applications
                _buildJourneyNode(
                  context,
                  stepNumber: '04',
                  emoji: 'JOB',
                  title: 'Job Tracker & Career Accelerator',
                  subtitle: 'Use your live projects and publications to secure top offers.',
                  accentColor: VelvetColors.mint,
                  bullets: [
                    'Visual pipeline (Saved → Applied → Interview → Offer)',
                    'PDF Resume Matcher against job descriptions',
                    'Global LPA & multi-currency take-home salary calculator',
                  ],
                  actionLabel: 'Open Job Tracker →',
                  onTapAction: () {
                    Navigator.pop(context);
                    context.go('/jobs');
                  },
                ),

                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildConnector(BuildContext context, String label) {
    return Column(
      children: [
        Container(
          width: 2,
          height: 18,
          color: VelvetColors.coralPeach.withValues(alpha: 0.4),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: VelvetColors.coralPeach.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: VelvetColors.coralPeach.withValues(alpha: 0.3)),
          ),
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              color: VelvetColors.coralPeach,
            ),
          ),
        ),
        Container(
          width: 2,
          height: 18,
          color: VelvetColors.coralPeach.withValues(alpha: 0.4),
        ),
      ],
    );
  }

  Widget _buildJourneyNode(
    BuildContext context, {
    required String stepNumber,
    required String emoji,
    required String title,
    required String subtitle,
    required Color accentColor,
    required List<String> bullets,
    required String actionLabel,
    required VoidCallback onTapAction,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: VelvetColors.cardSurface(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: accentColor.withValues(alpha: 0.35), width: 1.3),
        boxShadow: [
          BoxShadow(
            color: accentColor.withValues(alpha: 0.08),
            blurRadius: 14,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'STAGE $stepNumber',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    color: accentColor,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ProfessionalIcon(emoji, size: 18),
              const Spacer(),
              TextButton(
                onPressed: () {
                  HapticFeedback.lightImpact();
                  onTapAction();
                },
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  actionLabel,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.bold,
                    color: accentColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            title,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: VelvetColors.textPrimary(context),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 11.5,
              color: VelvetColors.textSecondary(context),
            ),
          ),
          const SizedBox(height: 10),
          ...bullets.map(
            (b) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 2.0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.check_circle_rounded, size: 13, color: accentColor),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      b,
                      style: TextStyle(
                        fontSize: 11,
                        color: VelvetColors.textPrimary(context),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
