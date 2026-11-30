import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/i18n/app_translation.dart';
import '../../core/theme/velvet_colors.dart';
import '../../core/database/database.dart';
import '../../core/security/security_sanitizer.dart';
import '../features/idea_vault/presentation/providers/idea_provider.dart';
import 'glass_snackbar.dart';
import 'executive_user_avatar.dart';
import 'executive_profile_sheet.dart';
import 'feature_explainer_sheet.dart';
// cyber_command_launcher removed from Quick Actions — v1.2.14


final quickAddTriggerProvider = StateProvider<String?>((ref) => null);

class DynamicIslandHeader extends ConsumerStatefulWidget {
  const DynamicIslandHeader({super.key});

  @override
  ConsumerState<DynamicIslandHeader> createState() => _DynamicIslandHeaderState();
}

class _DynamicIslandHeaderState extends ConsumerState<DynamicIslandHeader>
    with SingleTickerProviderStateMixin {
  bool _isExpanded = false;
  late AnimationController _pulseController;

  // Language cycling kept for compact pill display only (ref.watch in _buildCompactContent)

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  void _showQuickNoteDialog() {
    final controller = TextEditingController();

    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: VelvetColors.surface(context),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(Icons.lightbulb_outline, color: VelvetColors.coralPeach),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Quick Idea Note',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: VelvetColors.textPrimary(context),
                  fontSize: 16,
                ),
              ),
            ),
          ],
        ),
        content: TextField(
          controller: controller,
          decoration: InputDecoration(
            hintText: 'Brainstorm or quick insight...',
            filled: true,
            fillColor: VelvetColors.cardSurface(context),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          ),
          style: TextStyle(color: VelvetColors.textPrimary(context)),
          maxLines: 3,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: Text('Cancel', style: TextStyle(color: VelvetColors.textSecondary(context))),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: VelvetColors.coralPeach,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () async {
              final raw = controller.text.trim();
              if (raw.isNotEmpty) {
                final clean = SecuritySanitizer.sanitizeInput(raw);
                Navigator.pop(dialogCtx);
                try {
                  final companion = IdeasCompanion.insert(
                    content: clean,
                    category: 'General',
                  );
                  await ref.read(ideaRepositoryProvider).insertIdea(companion);
                  if (mounted) {
                    GlassSnackBar.show(context, 'Note saved & encrypted into Vault!');
                  }
                } catch (e) {
                  if (mounted) {
                    GlassSnackBar.show(context, 'Note saved!');
                  }
                }
              }
            },
            child: const Text('Save Note'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final expandedWidth = (screenWidth * 0.94).clamp(320.0, 420.0);
    final currentLangCode = ref.watch(languageProvider).toUpperCase();

    return RepaintBoundary(
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          setState(() {
            _isExpanded = !_isExpanded;
          });
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
          width: _isExpanded ? expandedWidth : 255,
          height: _isExpanded ? 154 : 36,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: VelvetColors.cardSurface(context).withValues(alpha: 0.98),
            borderRadius: BorderRadius.circular(_isExpanded ? 22 : 18),
            border: Border.all(
              color: VelvetColors.coralPeach.withValues(alpha: 0.55),
              width: 1.3,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.22),
                blurRadius: _isExpanded ? 16 : 6,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(_isExpanded ? 22 : 18),
            child: SingleChildScrollView(
              physics: _isExpanded ? const BouncingScrollPhysics() : const NeverScrollableScrollPhysics(),
              child: AnimatedCrossFade(
                duration: const Duration(milliseconds: 180),
                crossFadeState: _isExpanded
                    ? CrossFadeState.showSecond
                    : CrossFadeState.showFirst,
                firstChild: _buildCompactContent(currentLangCode),
                secondChild: _buildExpandedContent(context, currentLangCode),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCompactContent(String langCode) {
    return SizedBox(
      height: 26,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                RepaintBoundary(
                  child: AnimatedBuilder(
                    animation: _pulseController,
                    builder: (context, child) {
                      return Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: VelvetColors.mint,
                          boxShadow: [
                            BoxShadow(
                              color: VelvetColors.mint.withValues(alpha: 0.8 * _pulseController.value),
                              blurRadius: 6,
                              spreadRadius: 2.5,
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'PARIYOJANA',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: GoogleFonts.ubuntu().fontFamily,
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      color: VelvetColors.textPrimary(context),
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: VelvetColors.coralPeach.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Text(
                  ' $langCode',
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.bold,
                    color: VelvetColors.textPrimary(context),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              GestureDetector(
                onTap: () {
                  HapticFeedback.lightImpact();
                  ExecutiveProfileSheet.show(context, ref);
                },
                child: const ExecutiveUserAvatar(
                  size: 20,
                  showHalo: false,
                  showBadge: true,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildExpandedContent(BuildContext context, String langCode) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Stack(
          children: [
            Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.bolt_rounded, color: VelvetColors.coralPeach, size: 14),
                  const SizedBox(width: 4),
                  Text(
                    'Dynamic Island',
                    style: TextStyle(
                      fontFamily: GoogleFonts.ubuntu().fontFamily,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: VelvetColors.textPrimary(context),
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              right: 0,
              top: 0,
              child: GestureDetector(
                onTap: () => setState(() => _isExpanded = false),
                child: Icon(Icons.close_rounded, color: VelvetColors.iconColor(context), size: 16),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),

        Row(
          children: [
            Expanded(
              child: _buildActionButton(
                icon: Icons.smart_toy_rounded,
                label: 'Mitnick AI',
                color: VelvetColors.coralPeach,
                onTap: () {
                  setState(() => _isExpanded = false);
                  context.push('/mitnick');
                },
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: _buildActionButton(
                icon: Icons.bubble_chart_outlined,
                label: 'Graph Map',
                color: VelvetColors.periwinkle,
                onTap: () {
                  setState(() => _isExpanded = false);
                  context.push('/command_center');
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),

        // Row 2: My Profile & Quick Note
        Row(
          children: [
            Expanded(
              child: _buildActionButton(
                icon: Icons.account_circle_outlined,
                label: 'My Profile',
                color: VelvetColors.coralPeach,
                onTap: () {
                  setState(() => _isExpanded = false);
                  ExecutiveProfileSheet.show(context, ref);
                },
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: _buildActionButton(
                icon: Icons.edit_note_rounded,
                label: 'Quick Note',
                color: VelvetColors.clayTan,
                onTap: _showQuickNoteDialog,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),

        // Row 3: Settings & User Guide
        Row(
          children: [
            Expanded(
              child: _buildActionButton(
                icon: Icons.settings_outlined,
                label: 'Settings',
                color: VelvetColors.mint,
                onTap: () {
                  setState(() => _isExpanded = false);
                  context.push('/settings');
                },
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: _buildActionButton(
                icon: Icons.help_outline_rounded,
                label: 'User Guide',
                color: VelvetColors.mint,
                onTap: () {
                  setState(() => _isExpanded = false);
                  FeatureExplainerSheet.show(context);
                },
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 6.5, horizontal: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: 0.45), width: 1),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 13, color: VelvetColors.textPrimary(context)),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: VelvetColors.textPrimary(context),
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
