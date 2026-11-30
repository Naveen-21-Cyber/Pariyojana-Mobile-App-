import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/security/auth_service.dart';
import '../../core/haptics/haptic_service.dart';
import '../../core/theme/velvet_colors.dart';
import '../../shared_widgets/glass_container.dart';
import '../../shared_widgets/liquid_fab.dart';
import '../../shared_widgets/pariyojana_logo.dart';
import '../../shared_widgets/dynamic_island.dart';
import '../../shared_widgets/gita_shloka_dialog.dart';
import '../../shared_widgets/whats_new_dialog.dart';
import '../../shared_widgets/happy_diwali_dialog.dart';
import '../../shared_widgets/pre_register_reward_dialog.dart';
import '../../shared_widgets/quick_thought_capture_sheet.dart';
import '../../shared_widgets/executive_profile_sheet.dart';
import '../../shared_widgets/feature_explainer_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../shared_widgets/app_introduction_sheet.dart';
import '../../shared_widgets/tab_tour.dart';
import '../../core/database/database.dart';
import '../../core/home_widget/home_widget_service.dart';
import '../../core/sounds/sound_service.dart';
import '../../core/demo/demo_workspace_service.dart';
import '../../shared_widgets/app_spotlight_modal.dart';
import '../research_tracker/presentation/widgets/pdf_research_summarizer.dart';
import '../job_tracker/presentation/widgets/pdf_resume_matcher.dart';
import '../../core/review/review_service.dart';
import '../engagement/data/smart_reminder_service.dart';
import '../engagement/presentation/diya_flame_widget.dart';
import '../engagement/presentation/hyper_sprint_modal.dart';
import '../engagement/presentation/idea_slot_machine_modal.dart';
import '../streak/presentation/streak_provider.dart';
import '../streak/presentation/streak_widgets.dart';
import '../../shared_widgets/play_store_rating_dialog.dart';

final quickCaptureTriggerProvider = StateProvider<int?>((ref) => null);

class NavigationShell extends ConsumerStatefulWidget {
  final StatefulNavigationShell navigationShell;

  const NavigationShell({
    super.key,
    required this.navigationShell,
  });

  @override
  ConsumerState<NavigationShell> createState() => _NavigationShellState();
}

class _NavigationShellState extends ConsumerState<NavigationShell> with WidgetsBindingObserver {
  final GlobalKey _navVaultKey = GlobalKey();
  final GlobalKey _navProjectsKey = GlobalKey();
  final GlobalKey _navResearchKey = GlobalKey();
  final GlobalKey _navJobsKey = GlobalKey();
  final GlobalKey _navFabKey = GlobalKey();
  final GlobalKey _navTopBarKey = GlobalKey();
  bool _shlokaShown = false;
  bool _fabCoachmarkDismissed = true;

  // Auto-lock: lock vault after 5 min in background
  DateTime? _backgroundedAt;
  static const Duration _autoLockDuration = Duration(minutes: 5);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _showFirstTimeBlueprintIfNeeded();
      HomeWidgetService.listenForWidgetClicks(ref);
      _checkPendingQuickCapture();
      _checkFabCoachmark();
      ref.read(demoWorkspaceServiceProvider).checkIsActive();
      _scheduleSmartReminder();
      _checkPlayStoreRatingPrompt();
    });
  }

  Future<void> _checkPlayStoreRatingPrompt() async {
    // Delay slightly to let initial screen transition render smoothly
    await Future.delayed(const Duration(seconds: 3));
    if (mounted) {
      await PlayStoreRatingDialog.checkAndShowEvery10Days(context);
    }
  }

  Future<void> _scheduleSmartReminder() async {
    try {
      final svc = SmartReminderService();
      await svc.init();
      await svc.scheduleDailyReminder();
    } catch (_) {}
  }

  Future<void> _checkFabCoachmark() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final dismissed = prefs.getBool('pariyojana_fab_coachmark_dismissed') ?? false;
      if (!dismissed && mounted) {
        setState(() => _fabCoachmarkDismissed = false);
        Future.delayed(const Duration(seconds: 5), () {
          if (mounted && !_fabCoachmarkDismissed) {
            setState(() => _fabCoachmarkDismissed = true);
            prefs.setBool('pariyojana_fab_coachmark_dismissed', true);
          }
        });
      }
    } catch (_) {}
  }

  void _checkPendingQuickCapture() {
    if (ref.read(pendingQuickCaptureProvider)) {
      ref.read(pendingQuickCaptureProvider.notifier).state = false;
      widget.navigationShell.goBranch(0);
      QuickThoughtCaptureSheet.show(context);
    }
  }

  Future<void> _showFirstTimeBlueprintIfNeeded() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      final forceWelcome = prefs.getBool('pariyojana_show_welcome_on_mount') ?? false;
      final blueprintShown = prefs.getBool('pariyojana_app_blueprint_shown') ?? false;

      if (forceWelcome || !blueprintShown) {
        await prefs.setBool('pariyojana_show_welcome_on_mount', false);
        await prefs.setBool('pariyojana_app_blueprint_shown', true);
        if (mounted) {
          await showModalBottomSheet(
            context: context,
            useRootNavigator: true,
            isScrollControlled: true,
            enableDrag: true,
            isDismissible: true,
            backgroundColor: Colors.transparent,
            builder: (context) => const AppIntroductionSheet(),
          );
        }
      }
    } catch (_) {}

    if (mounted && !_shlokaShown) {
      _shlokaShown = true;
      await GitaStartupDialog.showIfNeeded(context, ref);
      if (mounted) {
        if (HappyDiwaliDialog.isDiwaliActive) {
          // Show What's New first (which chains Diwali greeting after it closes)
          final showedWhatsNew = await WhatsNewDialog.showIfNeeded(context, ref, showDiwaliAfter: true);
          // If What's New was already seen in a prior session, ensure Diwali greeting is shown
          if (mounted && !showedWhatsNew) {
            await HappyDiwaliDialog.showIfNeeded(context, showWhatsNewAfter: true);
          }
        } else {
          await WhatsNewDialog.showIfNeeded(context, ref, showDiwaliAfter: false);
        }
      }
      if (mounted) {
        await PreRegisterRewardDialog.showIfNeeded(context, ref);
      }
      if (mounted && widget.navigationShell.currentIndex == 0) {
        await TabTour.showIfNeeded(
          AppTab.vault,
          context,
          anchorKey: _navVaultKey,
          onTry: (ctx) => QuickThoughtCaptureSheet.show(ctx),
        );
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      _backgroundedAt = DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      if (_backgroundedAt != null) {
        final elapsed = DateTime.now().difference(_backgroundedAt!);
        if (elapsed >= _autoLockDuration) {
          ref.read(authServiceProvider.notifier).lock();
          try {
            ref.read(soundServiceProvider).pauseMusic();
          } catch (_) {}
          if (mounted) {
            context.go('/pin_login');
          }
        }
        _backgroundedAt = null;
      }
      // Review prompt: natural exit point when app resumes
      unawaited(ReviewService.requestReviewIfEligible());
    }
  }

  void _onTap(int index) {
    ref.read(hapticServiceProvider).tabSwitch();

    widget.navigationShell.goBranch(
      index,
      initialLocation: index == widget.navigationShell.currentIndex,
    );

    // Show tab-specific onboarding tour on first visit (frame-synchronized)
    const tabs = [AppTab.vault, AppTab.projects, AppTab.research, AppTab.jobs];
    if (index >= 0 && index < tabs.length) {
      final targetTab = tabs[index];
      final keys = [_navVaultKey, _navProjectsKey, _navResearchKey, _navJobsKey];
      final actions = <void Function(BuildContext)>[
        (ctx) => QuickThoughtCaptureSheet.show(ctx),
        (ctx) => ref.read(quickCaptureTriggerProvider.notifier).state = 1,
        (ctx) => PdfResearchSummarizerSheet.show(ctx),
        (ctx) => PdfResumeMatcherModal.show(ctx),
      ];
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (widget.navigationShell.currentIndex == index) {
          TabTour.showIfNeeded(
            targetTab,
            context,
            anchorKey: keys[index],
            onTry: actions[index],
          );
        }
      });
    }

    // Sync Android home widget on tab interaction
    final db = ref.read(databaseProvider);
    if (db != null) {
      HomeWidgetService.syncWithDatabase(db);
    }
  }


  Future<void> _handleExitApp() async {
    final isEligibleForReview = await ReviewService.isEligible();
    if (!mounted) return;

    final shouldExit = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        return Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: const Color(0xFF0F172A),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border.all(color: VelvetColors.coralPeach.withValues(alpha: 0.2)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: isDark ? Colors.white24 : Colors.black12,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Exit Pariyojana?',
                style: GoogleFonts.ubuntu(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: VelvetColors.textPrimary(ctx),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                isEligibleForReview
                    ? 'Enjoying your sovereign workspace? A quick 5-star rating on Google Play means the world to us! ⭐'
                    : 'Are you sure you want to exit the app?',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: VelvetColors.textSecondary(ctx),
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 20),
              if (isEligibleForReview) ...[
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: VelvetColors.coralPeach,
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(48),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  icon: const Icon(Icons.star_rounded, color: Colors.amber, size: 20),
                  label: const Text('Rate 5 Stars ⭐⭐⭐⭐⭐', style: TextStyle(fontWeight: FontWeight.bold)),
                  onPressed: () async {
                    Navigator.pop(ctx, false);
                    await ReviewService.requestReviewIfEligible();
                  },
                ),
                const SizedBox(height: 10),
              ],
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(44),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        side: BorderSide(color: VelvetColors.border(ctx)),
                      ),
                      onPressed: () => Navigator.pop(ctx, false),
                      child: Text('Stay', style: TextStyle(color: VelvetColors.textPrimary(ctx))),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isEligibleForReview
                            ? (isDark ? Colors.white12 : Colors.black12)
                            : const Color(0xFFEF4444),
                        foregroundColor: isEligibleForReview
                            ? VelvetColors.textPrimary(ctx)
                            : Colors.white,
                        minimumSize: const Size.fromHeight(44),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        elevation: 0,
                      ),
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Exit App', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );

    if (shouldExit == true) {
      await SystemNavigator.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<bool>(pendingQuickCaptureProvider, (previous, next) {
      if (next) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            ref.read(pendingQuickCaptureProvider.notifier).state = false;
            widget.navigationShell.goBranch(0);
            QuickThoughtCaptureSheet.show(context);
          }
        });
      }
    });

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        if (widget.navigationShell.currentIndex != 0) {
          widget.navigationShell.goBranch(0);
          return;
        }
        await _handleExitApp();
      },
      child: Scaffold(
        backgroundColor: VelvetColors.background(context),
        extendBody: true,
        body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // 1. Top Header Deck (Dynamic Island on top + Top Nav Bar below it)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 4.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // A. Dynamic Island Pill
                  Align(
                    alignment: Alignment.topCenter,
                    child: KeyedSubtree(
                      key: _navTopBarKey,
                      child: const DynamicIslandHeader(),
                    ),
                  ),

                  const SizedBox(height: 8),
                  // B. Upgraded Top Bar: Clean floating bar (tab name badge removed for small-screen responsiveness)
                  RepaintBoundary(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4.0, vertical: 4.0),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          // Left: Logo + App Name (bold, clear, prominent)
                          Flexible(
                            child: InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: () {
                                showModalBottomSheet(
                                  context: context,
                                  isScrollControlled: true,
                                  backgroundColor: Colors.transparent,
                                  builder: (context) => const AppIntroductionSheet(),
                                );
                              },
                              child: Tooltip(
                                message: 'Executive App Blueprint & Philosophy Deck',
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const PariyojanaLogo(size: 28),
                                    const SizedBox(width: 8),
                                    Flexible(
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(
                                          'PARIYOJANA',
                                          style: TextStyle(
                                            fontFamily: GoogleFonts.ubuntu().fontFamily,
                                            fontSize: 17,
                                            fontWeight: FontWeight.w900,
                                            color: VelvetColors.textPrimary(context),
                                            letterSpacing: 0.8,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),

                          // Right: Action Buttons (Mitnick AI, Search, Palette, Settings)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // Mitnick AI Assistant Trigger
                              _buildTopBarButton(
                                icon: Icons.auto_awesome_rounded,
                                tooltip: 'Mitnick AI Assistant',
                                color: const Color(0xFFA855F7),
                                onPressed: () {
                                  ref.read(hapticServiceProvider).mediumImpact();
                                  context.push('/mitnick');
                                },
                              ),
                              // Universal Search (magnifier glass)
                              _buildTopBarButton(
                                icon: Icons.search_rounded,
                                tooltip: 'Universal Search',
                                color: const Color(0xFF10B981),
                                onPressed: () {
                                  ref.read(hapticServiceProvider).lightTap();
                                  context.push('/search');
                                },
                              ),
                              // Command Palette / Spotlight (replaces Inspired Orbit slot)
                              _buildTopBarButton(
                                icon: Icons.apps_rounded,
                                tooltip: 'Command Palette',
                                color: const Color(0xFF8B5CF6),
                                onPressed: () {
                                  ref.read(hapticServiceProvider).lightTap();
                                  AppSpotlightModal.show(context);
                                },
                              ),
                              _buildTopBarButton(
                                icon: Icons.settings_outlined,
                                tooltip: 'Settings',
                                color: VelvetColors.textPrimary(context),
                                onPressed: () => context.push('/settings'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),



          // 2. Screen Content: Expanded to fill remaining height with ZERO overlap
          Expanded(
            child: widget.navigationShell,
          ),
        ],
      ),
    ),
    floatingActionButton: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!_fabCoachmarkDismissed)
          GestureDetector(
            onTap: () {
              setState(() => _fabCoachmarkDismissed = true);
              SharedPreferences.getInstance().then(
                  (p) => p.setBool('pariyojana_fab_coachmark_dismissed', true));
            },
            child: Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: VelvetColors.coralPeach,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: VelvetColors.coralPeach.withValues(alpha: 0.35),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Tap + to Quick Capture',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 10.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
        KeyedSubtree(
          key: _navFabKey,
          child: LiquidFab(
            onPressed: () {
            if (!_fabCoachmarkDismissed) {
              setState(() => _fabCoachmarkDismissed = true);
              SharedPreferences.getInstance().then(
                  (p) => p.setBool('pariyojana_fab_coachmark_dismissed', true));
            }
            _showSpeedDialSheet(context, ref);
          },
          icon: const Icon(Icons.add, color: Colors.white, size: 28),
          tooltip: 'Quick Capture Speed Dial',
        ),
        ),
      ],
    ),
    floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
    bottomNavigationBar: Builder(
      builder: (context) {
        final screenWidth = MediaQuery.of(context).size.width;
        final outerHPad = screenWidth < 360 ? 8.0 : screenWidth < 400 ? 12.0 : 16.0;
        final innerHPad = screenWidth < 360 ? 4.0 : 8.0;
        final fabSpacerWidth = screenWidth < 360 ? 32.0 : screenWidth < 400 ? 38.0 : 44.0;

        return RepaintBoundary(
          child: Container(
            color: Colors.transparent,
            child: SafeArea(
              minimum: const EdgeInsets.only(bottom: 12),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: outerHPad),
                child: GlassContainer(
                  borderRadius: 24,
                  blurSigma: 8,
                  showSpecularHighlight: false,
                  showBorder: false,
                  padding: EdgeInsets.symmetric(vertical: 8, horizontal: innerHPad),
                  child: Row(
                    children: [
                      Expanded(
                        child: _buildNavItem(
                          context,
                          0,
                          Icons.lightbulb_outline_rounded,
                          Icons.lightbulb_rounded,
                          'Vault',
                          const Color(0xFFF59E0B), // Warm Gold Amber
                          key: _navVaultKey,
                        ),
                      ),
                      Expanded(
                        child: _buildNavItem(
                          context,
                          1,
                          Icons.folder_open_rounded,
                          Icons.folder_rounded,
                          'Projects',
                          const Color(0xFF10B981), // Vibrant Mint Emerald
                          key: _navProjectsKey,
                        ),
                      ),
                      SizedBox(width: fabSpacerWidth), // Space for FAB
                      Expanded(
                        child: _buildNavItem(
                          context,
                          2,
                          Icons.menu_book_outlined,
                          Icons.menu_book_rounded,
                          'Research',
                          const Color(0xFF6366F1), // Electric Indigo Periwinkle
                          key: _navResearchKey,
                        ),
                      ),
                      Expanded(
                        child: _buildNavItem(
                          context,
                          3,
                          Icons.work_outline_rounded,
                          Icons.work_rounded,
                          'Jobs',
                          const Color(0xFF06B6D4), // Crisp Sky Cyan
                          key: _navJobsKey,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    ),
      ),
    );
  }

  Widget _buildNavItem(
    BuildContext context,
    int index,
    IconData unselectedIcon,
    IconData selectedIcon,
    String label,
    Color activeColor, {
    Key? key,
  }) {
    final isSelected = index == widget.navigationShell.currentIndex;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final color = isSelected
        ? activeColor
        : (isDark ? const Color(0xFF94A3B8) : const Color(0xFF475569));
    final screenWidth = MediaQuery.of(context).size.width;
    final iconSize = screenWidth < 360 ? 19.0 : 21.0;
    final fontSize = screenWidth < 360 ? 10.0 : 11.0;

    return InkWell(
      key: key,
      onTap: () => _onTap(index),
      borderRadius: BorderRadius.circular(16),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeInOut,
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
        decoration: BoxDecoration(
          color: isSelected
              ? activeColor.withValues(alpha: isDark ? 0.18 : 0.12)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(isSelected ? selectedIcon : unselectedIcon, color: color, size: iconSize),
            const SizedBox(height: 3),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                style: TextStyle(
                  fontSize: fontSize,
                  fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                  color: color,
                  letterSpacing: isSelected ? 0.15 : 0.0,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showSpeedDialSheet(BuildContext context, WidgetRef ref) {
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.58,
        minChildSize: 0.35,
        maxChildSize: 0.85,
        expand: false,
        builder: (context, scrollController) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          decoration: BoxDecoration(
            color: VelvetColors.surface(context),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: ListView(
            controller: scrollController,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: VelvetColors.border(context),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Center(
                child: Text(
                  'Quick Action Speed Dial',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: VelvetColors.textPrimary(context)),
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                alignment: WrapAlignment.spaceAround,
                children: [
                  _buildSpeedDialOption(context, ref, 'Quick Idea', Icons.lightbulb_outline, VelvetColors.coralPeach, 0),
                  _buildSpeedDialOption(context, ref, 'Quick Project', Icons.folder_open_outlined, VelvetColors.mint, 1),
                  _buildSpeedDialOption(context, ref, 'Quick Paper', Icons.menu_book_outlined, VelvetColors.periwinkle, 2),
                  _buildSpeedDialOption(context, ref, 'Quick Job', Icons.work_outline_outlined, VelvetColors.clayTan, 3),
                ],
              ),
              const SizedBox(height: 14),
              const Divider(),
              const SizedBox(height: 10),
              Center(
                child: Text('Power Features & Command Deck:', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: VelvetColors.textSecondary(context))),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  ActionChip(
                    avatar: const Icon(Icons.explore_rounded, size: 14, color: VelvetColors.coralPeach),
                    label: const Text('Feature Guide', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold)),
                    onPressed: () {
                      Navigator.pop(context);
                      FeatureExplainerSheet.show(
                        context,
                        initialTabIndex: widget.navigationShell.currentIndex + 1,
                      );
                    },
                  ),
                  ActionChip(
                    avatar: const Icon(Icons.flash_on_rounded, size: 14, color: VelvetColors.coralPeach),
                    label: const Text('Quick Thought', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold)),
                    onPressed: () {
                      Navigator.pop(context);
                      QuickThoughtCaptureSheet.show(context);
                    },
                  ),
                  ActionChip(
                    avatar: const Icon(Icons.account_circle_outlined, size: 14, color: VelvetColors.coralPeach),
                    label: const Text('Executive Profile', style: TextStyle(fontSize: 10.5)),
                    onPressed: () {
                      Navigator.pop(context);
                      ExecutiveProfileSheet.show(context, ref);
                    },
                  ),
                  ActionChip(
                    avatar: const Icon(Icons.auto_awesome_rounded, size: 14, color: VelvetColors.coralPeach),
                    label: const Text('Mitnick AI', style: TextStyle(fontSize: 10.5)),
                    onPressed: () {
                      Navigator.pop(context);
                      context.push('/mitnick');
                    },
                  ),
                ],
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSpeedDialOption(BuildContext context, WidgetRef ref, String label, IconData icon, Color color, int index) {
    return GestureDetector(
      onTap: () {
        Navigator.pop(context);
        widget.navigationShell.goBranch(index);
        Future.delayed(const Duration(milliseconds: 120), () {
          ref.read(quickCaptureTriggerProvider.notifier).state = index;
        });
      },
      child: SizedBox(
        width: 70,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.20),
                shape: BoxShape.circle,
                border: Border.all(color: color, width: 1.5),
              ),
              child: Icon(icon, color: VelvetColors.iconColor(context), size: 24),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: VelvetColors.textPrimary(context)),
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              maxLines: 2,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBarButton({
    IconData? icon,
    Widget? customIcon,
    required String tooltip,
    required Color color,
    required VoidCallback onPressed,
  }) {
    return Material(
      color: Colors.transparent,
      child: IconButton(
        icon: customIcon ?? Icon(icon!, color: color, size: 20),
        tooltip: tooltip,
        splashRadius: 18,
        padding: const EdgeInsets.all(4),
        constraints: const BoxConstraints(minWidth: 32, minHeight: 34),
        onPressed: () {
          HapticFeedback.lightImpact();
          onPressed();
        },
      ),
    );
  }

}

/// Compact navbar Diya pill: transitions from green flame (unlit today)
/// to saffron/orange flame (completed today) and opens [StreakCard] on tap.
class TopNavbarDiyaPill extends ConsumerWidget {
  const TopNavbarDiyaPill({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final streakAsync = ref.watch(streakProvider);
    final snap = streakAsync.valueOrNull;
    final days = snap?.currentDays ?? 0;
    final lit = snap?.completedToday ?? false;
    final accent = lit ? const Color(0xFFFF6D00) : const Color(0xFF00C853);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Tooltip(
      message: lit
          ? 'Diya Lit ($days day streak) — Tap for Streak Card'
          : 'Light today\'s Diya ($days day streak) — Tap for Streak Card',
      child: InkWell(
        key: const Key('navbar_diya_pill'),
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          HapticFeedback.lightImpact();
          showModalBottomSheet(
            context: context,
            useRootNavigator: true,
            isScrollControlled: true,
            backgroundColor: Colors.transparent,
            builder: (sheetCtx) => DraggableScrollableSheet(
              initialChildSize: 0.56,
              minChildSize: 0.40,
              maxChildSize: 0.88,
              expand: false,
              builder: (_, controller) => Container(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 16),
                decoration: BoxDecoration(
                  color: VelvetColors.surface(sheetCtx),
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                  border: Border.all(color: accent.withValues(alpha: 0.55), width: 1.4),
                ),
                child: ListView(
                  controller: controller,
                  children: [
                    Center(
                      child: Container(
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: VelvetColors.border(sheetCtx),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const StreakCard(),
                    const SizedBox(height: 8),
                    _DiyaFocusActionBar(
                      parentContext: context,
                      sheetContext: sheetCtx,
                      days: days,
                      lit: lit,
                      accent: accent,
                    ),
                  ],
                ),
              ),
            ),
          );
        },
        child: Container(
          height: 32,
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          decoration: BoxDecoration(
            color: accent.withValues(alpha: isDark ? 0.16 : 0.11),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: accent.withValues(alpha: lit ? 0.65 : 0.50),
              width: 1.1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              DiyaFlameWidget(
                days: days > 0 ? days : 1,
                completedToday: lit,
                size: 14,
              ),
              const SizedBox(width: 3),
              Text(
                '$days',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: accent,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DiyaFocusActionBar extends ConsumerWidget {
  const _DiyaFocusActionBar({
    required this.parentContext,
    required this.sheetContext,
    required this.days,
    required this.lit,
    required this.accent,
  });

  final BuildContext parentContext;
  final BuildContext sheetContext;
  final int days;
  final bool lit;
  final Color accent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Row(
      children: [
        Expanded(
          child: _FocusQuickBtn(
            icon: Icons.timer_rounded,
            label: '5m Sprint',
            color: const Color(0xFF8B5CF6),
            onTap: () {
              Navigator.pop(sheetContext);
              showHyperSprint(parentContext);
            },
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _FocusQuickBtn(
            icon: Icons.casino_rounded,
            label: 'Spin Idea',
            color: const Color(0xFFF59E0B),
            onTap: () {
              Navigator.pop(sheetContext);
              showIdeaSlotMachine(parentContext);
            },
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _FocusQuickBtn(
            icon: Icons.psychology_rounded,
            label: 'Blinky',
            color: const Color(0xFF10B981),
            onTap: () {
              Navigator.pop(sheetContext);
              parentContext.push('/blinky_chat');
            },
          ),
        ),
      ],
    );
  }
}

class _FocusQuickBtn extends StatelessWidget {
  const _FocusQuickBtn({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withValues(alpha: 0.35)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 14, color: color),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: VelvetColors.textPrimary(context),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}