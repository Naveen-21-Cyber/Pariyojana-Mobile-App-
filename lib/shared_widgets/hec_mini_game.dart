import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import '../core/theme/velvet_colors.dart';
import '../core/haptics/haptic_service.dart';
import 'professional_icon.dart';

/// Interactive 4-Node Mini-Game demonstrating
/// "How Everything Connects" (HEC):
/// Idea Project Research Job
class HecMiniGame extends ConsumerStatefulWidget {
  final VoidCallback? onCompleted;
  final VoidCallback? onTryLive;

  const HecMiniGame({
    super.key,
    this.onCompleted,
    this.onTryLive,
  });

  @override
  ConsumerState<HecMiniGame> createState() => _HecMiniGameState();
}

class _HecMiniGameState extends ConsumerState<HecMiniGame> with SingleTickerProviderStateMixin {
  int _currentStep = 0; // 0 = start (need to tap idea), 1 = project, 2 = research, 3 = job, 4 = finished
  int? _inspectedStep;  // User tapped an already completed node to view details
  late final AnimationController _pulseController;
  late final Animation<double> _pulseAnimation;

  final List<Map<String, dynamic>> _nodes = [
    {
      'step': 0,
      'emoji': 'IDEA',
      'title': 'Idea Vault',
      'action': 'Capture Spark',
      'color': const Color(0xFFF59E0B),
      'path': '/ideas',
      'storyPrompt': 'Tap to capture raw flash insights and voice memos in 2s with offline AES-256 encryption.',
      'completionMsg': 'Spark Captured!"I want to build an AI edge tracker."Next: Promote it to an active project roadmap.',
    },
    {
      'step': 1,
      'emoji': 'DIR',
      'title': 'Projects',
      'action': 'Build Sprints',
      'color': VelvetColors.coralPeach,
      'path': '/projects',
      'storyPrompt': 'Tap to organize your idea into 6 agile sprints, tech stack modules, and sync with GitHub.',
      'completionMsg': 'Project Initialized!"Sprint tasks & tech stack configured."Next: Back your implementation with deep research papers.',
    },
    {
      'step': 2,
      'emoji': 'DOC',
      'title': 'Research',
      'action': 'Deep Insights',
      'color': VelvetColors.periwinkle,
      'path': '/research',
      'storyPrompt': 'Tap to connect arXiv papers, BibTeX citations, and scientific Markdown notes directly to your project.',
      'completionMsg': 'Research Connected!"2 arXiv papers & LaTeX notes attached."Next: Leverage your verified work for career offers.',
    },
    {
      'step': 3,
      'emoji': 'JOB',
      'title': 'Job Tracker',
      'action': 'Land Career',
      'color': VelvetColors.mint,
      'path': '/jobs',
      'storyPrompt': 'Tap to add your completed project as bulletproof proof-of-work in your job hunt pipeline.',
      'completionMsg': 'Career Offer Unlocked! Hiring teams see proven engineering and published citations in your portfolio!',
    },
  ];

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 0.95, end: 1.05).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOutCubic),
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  void _onNodeTap(int index) {
    if (index == _currentStep) {
      // Advance to next step with differentiated tactile haptics
      if (_currentStep == 3) {
        ref.read(hapticServiceProvider).successPattern();
      } else {
        ref.read(hapticServiceProvider).mechanicalTick();
      }
      setState(() {
        _currentStep++;
        _inspectedStep = null;
      });
      if (_currentStep == 4 && widget.onCompleted != null) {
        widget.onCompleted!();
      }
    } else if (index < _currentStep) {
      ref.read(hapticServiceProvider).selectionClick();
      // View details of already completed node
      setState(() {
        _inspectedStep = (_inspectedStep == index) ? null : index;
      });
    }
  }

  void _resetGame() {
    ref.read(hapticServiceProvider).lightTap();
    setState(() {
      _currentStep = 0;
      _inspectedStep = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isComplete = _currentStep >= 4;

    return Container(
      decoration: BoxDecoration(
        color: VelvetColors.surface(context),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: isComplete
              ? VelvetColors.mint.withValues(alpha: 0.6)
              : VelvetColors.coralPeach.withValues(alpha: isDark ? 0.4 : 0.35),
          width: 1.6,
        ),
        boxShadow: [
          BoxShadow(
            color: (isComplete ? VelvetColors.mint : VelvetColors.coralPeach).withValues(alpha: isDark ? 0.2 : 0.08),
            blurRadius: 18,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Header Bar
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: (isComplete ? VelvetColors.mint : VelvetColors.coralPeach).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: (isComplete ? VelvetColors.mint : VelvetColors.coralPeach).withValues(alpha: 0.5),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      isComplete ?'PIPELINE MASTERED' : 'MINI-GAME SIMULATOR',
                      style: TextStyle(
                        fontFamily: GoogleFonts.ubuntu().fontFamily,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.2,
                        color: isComplete ? VelvetColors.mint : VelvetColors.coralPeach,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              if (_currentStep > 0)
                GestureDetector(
                  onTap: _resetGame,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: VelvetColors.surface(context),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: VelvetColors.border(context)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.refresh_rounded, size: 13, color: VelvetColors.textSecondary(context)),
                        const SizedBox(width: 4),
                        Text(
                          'Reset',
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: VelvetColors.textSecondary(context)),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),

          const SizedBox(height: 10),

          Text(
            isComplete
                ? 'The 4 Stages are Seamlessly Connected!'
                : 'Tap each node to experience the Pariyojana cycle:',
            style: TextStyle(
              fontFamily: GoogleFonts.ubuntu().fontFamily,
              fontSize: 13.5,
              fontWeight: FontWeight.bold,
              color: VelvetColors.textPrimary(context),
            ),
          ),

          const SizedBox(height: 14),

          // 4 Interactive Nodes Row with Connecting Arrows
          LayoutBuilder(
            builder: (context, constraints) {
              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: List.generate(7, (i) {
                  // Even indices are nodes (0, 2, 4, 6 -> 0, 1, 2, 3)
                  if (i % 2 == 0) {
                    final nodeIndex = i ~/ 2;
                    return _buildNodeItem(nodeIndex, isDark);
                  } else {
                    // Odd indices are connectors (1, 3, 5 -> after node 0, 1, 2)
                    final prevNodeIndex = (i - 1) ~/ 2;
                    final isConnected = _currentStep > prevNodeIndex;
                    return _buildConnector(isConnected, isDark);
                  }
                }),
              );
            },
          ),

          const SizedBox(height: 14),

          // Dynamic Guidance & Story Box
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            child: _buildStoryCard(isDark, isComplete),
          ),

          // Action Buttons when complete
          if (isComplete) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: VelvetColors.coralPeach,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      elevation: 2,
                    ),
                    icon: const Icon(Icons.rocket_launch_rounded, size: 16),
                    label: Text(
                      'Try In Live Workspace',
                      style: TextStyle(
                        fontFamily: GoogleFonts.ubuntu().fontFamily,
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    onPressed: () {
                      ref.read(hapticServiceProvider).mediumImpact();
                      if (widget.onTryLive != null) {
                        widget.onTryLive!();
                      } else {
                        Navigator.of(context).pop();
                        context.go('/ideas');
                      }
                    },
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildNodeItem(int index, bool isDark) {
    final node = _nodes[index];
    final isPassed = index < _currentStep;
    final isTarget = index == _currentStep;
    final isLocked = index > _currentStep;
    final isInspected = _inspectedStep == index;
    final nodeColor = node['color'] as Color;

    Widget nodeContent = GestureDetector(
      onTap: () => _onNodeTap(index),
      child: Container(
        width: 62,
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        decoration: BoxDecoration(
          color: isPassed
              ? nodeColor.withValues(alpha: isDark ? 0.25 : 0.15)
              : (isTarget
                  ? (isDark ? const Color(0xFF0A0A0C) : Colors.white)
                  : (isDark ? const Color(0xFF0A0A0C).withValues(alpha: 0.3) : Colors.grey.shade100)),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isInspected
                ? Colors.white
                : (isPassed
                    ? nodeColor
                    : (isTarget ? nodeColor : (isDark ? Colors.white12 : Colors.grey.shade300))),
            width: isInspected ? 2.5 : (isTarget || isPassed ? 2.0 : 1.0),
          ),
          boxShadow: isTarget
              ? [
                  BoxShadow(
                    color: nodeColor.withValues(alpha: 0.45),
                    blurRadius: 10,
                    spreadRadius: 1,
                  ),
                ]
              : (isPassed
                  ? [
                      BoxShadow(
                        color: nodeColor.withValues(alpha: 0.15),
                        blurRadius: 4,
                      ),
                    ]
                  : []),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Emoji or Checkmark
            Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                ProfessionalIcon(
                  node['emoji'] as String,
                  size: 22,
                  color: isLocked ? Colors.grey.withValues(alpha: 0.5) : nodeColor,
                ),
                if (isPassed)
                  Positioned(
                    right: -6,
                    bottom: -2,
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        color: nodeColor,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.check, size: 10, color: Colors.white),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              node['title'] as String,
              style: TextStyle(
                fontFamily: GoogleFonts.ubuntu().fontFamily,
                fontSize: 10,
                fontWeight: isTarget || isPassed ? FontWeight.bold : FontWeight.w500,
                color: isPassed || isTarget
                    ? (isDark ? Colors.white : Colors.black87)
                    : (isDark ? Colors.white38 : Colors.grey.shade500),
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 2),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1.5),
              decoration: BoxDecoration(
                color: isTarget
                    ? nodeColor.withValues(alpha: 0.2)
                    : (isPassed ? nodeColor.withValues(alpha: 0.12) : Colors.transparent),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                isTarget ?'TAP' : (isPassed ?'READY' : 'WAIT'),
                style: TextStyle(
                  fontSize: 8,
                  fontWeight: FontWeight.w900,
                  color: isTarget
                      ? nodeColor
                      : (isPassed ? nodeColor : (isDark ? Colors.white24 : Colors.grey.shade400)),
                  letterSpacing: 0.4,
                ),
              ),
            ),
          ],
        ),
      ),
    );

    if (isTarget) {
      return ScaleTransition(
        scale: _pulseAnimation,
        child: nodeContent,
      );
    }

    return nodeContent;
  }

  Widget _buildConnector(bool isConnected, bool isDark) {
    return Expanded(
      child: Container(
        height: 2.5,
        decoration: BoxDecoration(
          color: isConnected
              ? VelvetColors.coralPeach
              : (isDark ? Colors.white12 : Colors.grey.shade300),
          borderRadius: BorderRadius.circular(2),
          boxShadow: isConnected
              ? [
                  BoxShadow(
                    color: VelvetColors.coralPeach.withValues(alpha: 0.4),
                    blurRadius: 4,
                  ),
                ]
              : [],
        ),
      ),
    );
  }

  Widget _buildStoryCard(bool isDark, bool isComplete) {
    final displayIndex = _inspectedStep ?? (_currentStep < 4 ? _currentStep : 3);
    final node = _nodes[displayIndex];
    final color = node['color'] as Color;

    String text;
    String badge;

    if (_inspectedStep != null) {
      badge = 'STEP ${_inspectedStep! + 1}: ${node['title']}';
      text = node['completionMsg'] as String;
    } else if (isComplete) {
      badge = 'CYCLE COMPLETE';
      text = 'Idea Project Research Job ! Everything captured in Pariyojana compounds into concrete career proof with zero data leaks.';
    } else {
      badge = 'NEXT ACTION: TAP ${node['title'].toString().toUpperCase()}';
      text = node['storyPrompt'] as String;
    }

    return Container(
      key: ValueKey('${_currentStep}_$_inspectedStep'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: isDark ? 0.12 : 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: isDark ? 0.35 : 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.bolt_rounded, size: 14, color: color),
              const SizedBox(width: 4),
              Text(
                badge,
                style: TextStyle(
                  fontFamily: GoogleFonts.ubuntu().fontFamily,
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.8,
                  color: color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            text,
            style: TextStyle(
              fontSize: 12,
              height: 1.4,
              color: VelvetColors.textPrimary(context),
            ),
          ),
        ],
      ),
    );
  }
}
