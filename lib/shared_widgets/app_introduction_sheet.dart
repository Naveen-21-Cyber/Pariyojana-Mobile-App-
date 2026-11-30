import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/theme/velvet_colors.dart';
import '../core/haptics/haptic_service.dart';
import 'clay_card.dart';
import 'hec_mini_game.dart';
import 'professional_icon.dart';

class AppIntroductionSheet extends ConsumerStatefulWidget {
  final VoidCallback? onCompleted;
  final bool showCompleteButton;

  const AppIntroductionSheet({
    super.key,
    this.onCompleted,
    this.showCompleteButton = false,
  });

  @override
  ConsumerState<AppIntroductionSheet> createState() => _AppIntroductionSheetState();
}

class _AppIntroductionSheetState extends ConsumerState<AppIntroductionSheet>
    with TickerProviderStateMixin {
  final PageController _pageController = PageController();
  late final AnimationController _floatCtrl;
  int _currentPage = 0;
  final int _totalPages = 5;

  @override
  void initState() {
    super.initState();
    _floatCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _floatCtrl.dispose();
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _completeSetup() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('pariyojana_app_blueprint_shown', true);
    await prefs.setBool('pariyojana_show_welcome_on_mount', false);
    if (!mounted) return;
    if (widget.onCompleted != null) {
      widget.onCompleted!();
    } else {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final haptic = ref.read(hapticServiceProvider);

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(36)),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
        child: Container(
          height: MediaQuery.of(context).size.height * 0.92,
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF0A0F1D) : const Color(0xFFF7F5F0),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(36)),
            border: Border.all(
              color: VelvetColors.coralPeach.withValues(alpha: isDark ? 0.35 : 0.5),
              width: 1.8,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.6 : 0.2),
                blurRadius: 40,
                spreadRadius: 4,
                offset: const Offset(0, -6),
              ),
            ],
          ),
          child: Stack(
            children: [
              // ── Polish 1: Edge-Lit Specular Highlight Hairline ─────────────────
              Positioned(
                top: 0,
                left: 36,
                right: 36,
                height: 1.5,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Colors.transparent,
                        Colors.white.withValues(alpha: isDark ? 0.50 : 0.85),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 12),

              // Top Drag Handle, Guide Counter & Close Button
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: VelvetColors.coralPeach.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: VelvetColors.coralPeach.withValues(alpha: 0.4)),
                      ),
                      child: Text(
                        'GUIDE ${_currentPage + 1}/$_totalPages',
                        style: TextStyle(
                          fontFamily: GoogleFonts.ubuntu().fontFamily,
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                          color: VelvetColors.coralPeach,
                          letterSpacing: 1.2,
                        ),
                      ),
                    ),
                    Container(
                      width: 44,
                      height: 5,
                      decoration: BoxDecoration(
                        color: isDark ? Colors.white24 : const Color(0xFFCBD5E1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    IconButton(
                      icon: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05),
                          border: Border.all(color: isDark ? Colors.white12 : Colors.black12),
                        ),
                        child: Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: isDark ? Colors.white70 : const Color(0xFF64748B),
                        ),
                      ),
                      onPressed: () async {
                        await haptic.lightTap();
                        await _completeSetup();
                      },
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 8),

              // Whimsical Character & Brand Header (welcome guide.jpg)
              Center(
                child: AnimatedBuilder(
                  animation: _floatCtrl,
                  builder: (context, _) {
                    const lightOrange = Color(0xFFFFB074);
                    const peachOrange = Color(0xFFFF7A45);
                    final blendedColor = Color.lerp(lightOrange, peachOrange, _floatCtrl.value)!;
                    return Text(
                      'pariyojana',
                      style: GoogleFonts.ubuntu(
                        fontSize: 32,
                        fontWeight: FontWeight.w900,
                        color: blendedColor,
                        letterSpacing: -1.0,
                      ),
                    );
                  },
                ),
              ),

              const SizedBox(height: 6),

              // Whimsical Floating Planetary Characters Banner
              SizedBox(
                height: 72,
                child: AnimatedBuilder(
                  animation: _floatCtrl,
                  builder: (context, child) {
                    final val = _floatCtrl.value;
                    return Stack(
                      alignment: Alignment.center,
                      clipBehavior: Clip.none,
                      children: [
                        // Left: Saturn-like Green Sphere with Yellow Rings
                        Positioned(
                          left: 28,
                          top: 8 + math.sin(val * 2 * math.pi) * 4,
                          child: _buildWhimsicalSaturn(),
                        ),
                        // Coral Pink Peeking Character
                        Positioned(
                          left: 105,
                          top: 18 + math.sin((val + 0.3) * 2 * math.pi) * 3.5,
                          child: _buildWhimsicalCoral(),
                        ),
                        // Center: Hello~ Speech Bubble
                        Positioned(
                          top: 4 + math.sin((val + 0.6) * 2 * math.pi) * 3,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: const Color(0xFFE2E8F0), width: 1.5),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.08),
                                  blurRadius: 8,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: Text(
                              'Hello~ ',
                              style: GoogleFonts.ubuntu(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: const Color(0xFF1E293B),
                              ),
                            ),
                          ),
                        ),
                        // Golden Yellow Character with Spectacles
                        Positioned(
                          right: 105,
                          top: 14 + math.sin((val + 0.5) * 2 * math.pi) * 4,
                          child: _buildWhimsicalYellowWithGlasses(),
                        ),
                        // Right: Sky Blue Character
                        Positioned(
                          right: 28,
                          top: 10 + math.sin((val + 0.8) * 2 * math.pi) * 3.5,
                          child: _buildWhimsicalBlue(),
                        ),
                      ],
                    );
                  },
                ),
              ),

              const SizedBox(height: 10),

              // Multi-Slide PageView (6 slides: Start Here + 5 original)
              Expanded(
                child: PageView(
                  controller: _pageController,
                  onPageChanged: (page) {
                    setState(() => _currentPage = page);
                    haptic.lightTap();
                  },
                  children: [
                    // Slide 0: What is Pariyojana? — Executive Overview
                    _buildSlide(
                      badge: 'START HERE',
                      title: 'What is Pariyojana?',
                      subtitle: 'Your private command center — 4 tabs, one mission',
                      child: SingleChildScrollView(
                        physics: const BouncingScrollPhysics(),
                        child: Column(
                          children: [
                            const SizedBox(height: 4),
                            // Sanskrit Subhashita Card (Vibrant Velvet Sunset)
                            Container(
                              margin: const EdgeInsets.symmetric(vertical: 4),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: isDark ? const Color(0xFF1E293B) : Colors.white,
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: VelvetColors.coralPeach.withValues(alpha: isDark ? 0.45 : 0.6),
                                  width: 1.5,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: VelvetColors.coralPeach.withValues(alpha: isDark ? 0.2 : 0.08),
                                    blurRadius: 12,
                                    offset: const Offset(0, 3),
                                  ),
                                ],
                              ),
                              child: Column(
                                children: [
                                  Text(
                                    'उद्यमेन हि सिध्यन्ति कार्याणि न मनोरथैः।',
                                    style: TextStyle(
                                      fontFamily: GoogleFonts.ubuntu().fontFamily,
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.bold,
                                      color: isDark ? const Color(0xFFFFA05A) : VelvetColors.coralPeach,
                                      letterSpacing: 0.4,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '“Actions succeed through diligent effort, never by mere wishing.”',
                                    style: TextStyle(
                                      fontFamily: GoogleFonts.ubuntu().fontFamily,
                                      fontSize: 11,
                                      fontStyle: FontStyle.italic,
                                      color: isDark ? const Color(0xFFCBD5E1) : const Color(0xFF475569),
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 10),
                            // Hero one-liner
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    VelvetColors.coralPeach.withValues(alpha: isDark ? 0.22 : 0.12),
                                    VelvetColors.periwinkle.withValues(alpha: isDark ? 0.18 : 0.08),
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: VelvetColors.coralPeach.withValues(alpha: isDark ? 0.5 : 0.4),
                                  width: 1.5,
                                ),
                              ),
                              child: Text(
                                'Pariyojana captures your ideas , runs your projects , organises your research , and tracks your job hunt — all offline, all encrypted, just for you.',
                                style: TextStyle(
                                  fontFamily: GoogleFonts.ubuntu().fontFamily,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: VelvetColors.textPrimary(context),
                                  height: 1.5,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ),
                            const SizedBox(height: 14),
                            // 4 tab pills
                            Text(
                              'TAP ANY TAB AT THE BOTTOM TO BEGIN',
                              style: TextStyle(
                                fontFamily: GoogleFonts.ubuntu().fontFamily,
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.4,
                                color: VelvetColors.textSecondary(context),
                              ),
                            ),
                            const SizedBox(height: 10),
                            _buildStartHereTabRow(
                              emoji: 'IDEA',
                              label: 'Idea Vault',
                              action: 'Type or speak an idea → it\'s saved & encrypted instantly.',
                              color: Colors.amber.shade600,
                              isDark: isDark,
                            ),
                            const SizedBox(height: 8),
                            _buildStartHereTabRow(
                              emoji: 'GO',
                              label: 'Projects',
                              action: 'Add a project → move it through 6 stages to Done.',
                              color: VelvetColors.coralPeach,
                              isDark: isDark,
                            ),
                            const SizedBox(height: 8),
                            _buildStartHereTabRow(
                              emoji: 'LAB',
                              label: 'Research',
                              action: 'Paste a paper link or write notes → auto-indexed.',
                              color: VelvetColors.periwinkle,
                              isDark: isDark,
                            ),
                            const SizedBox(height: 8),
                            _buildStartHereTabRow(
                              emoji: 'JOB',
                              label: 'Job Tracker',
                              action: 'Add a company → track from Applied to Offer.',
                              color: VelvetColors.mint,
                              isDark: isDark,
                            ),
                            const SizedBox(height: 14),
                            // Pro tip
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                              decoration: BoxDecoration(
                                color: VelvetColors.mint.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: VelvetColors.mint.withValues(alpha: 0.35),
                                ),
                              ),
                              child: Row(
                                children: [
                                  const ProfessionalIcon('FAST', size: 18),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      'Pro tip: tap the search bar at the top anytime to jump anywhere in the app instantly.',
                                      style: TextStyle(
                                        fontFamily: GoogleFonts.ubuntu().fontFamily,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: VelvetColors.textPrimary(context),
                                        height: 1.4,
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

                    // Slide 2: Core Workspace Pillars + Interactive HEC Mini Game
                    _buildSlide(
                      badge: 'WORKSPACES',
                      title: 'Core System Pillars',
                      subtitle: '4 Streamlined modules built for execution',
                      child: SingleChildScrollView(
                        physics: const BouncingScrollPhysics(),
                        child: Column(
                          children: [
                            // Embedded HEC Mini-Game
                            Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: isDark ? const Color(0xFF1E293B) : Colors.white,
                                borderRadius: BorderRadius.circular(22),
                                border: Border.all(
                                  color: VelvetColors.coralPeach.withValues(alpha: 0.4),
                                  width: 1.5,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.05),
                                    blurRadius: 10,
                                    offset: const Offset(0, 3),
                                  ),
                                ],
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      const ProfessionalIcon('PLAY', size: 14),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          alignment: Alignment.centerLeft,
                                          child: Text(
                                            'INTERACTIVE PIPELINE: TAP NODES TO ADVANCE',
                                            style: GoogleFonts.ubuntu(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w900,
                                              letterSpacing: 0.8,
                                              color: VelvetColors.coralPeach,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  const HecMiniGame(),
                                ],
                              ),
                            ),

                            _buildPillarCard(
                              icon: Icons.lightbulb_rounded,
                              iconColor: Colors.amber.shade700,
                              title: 'Idea Vault — capture anything, fast',
                              desc: 'Type or speak an idea. AI instantly tags it. It lives encrypted on your device. Nothing leaves your phone.',
                            ),
                            const SizedBox(height: 10),
                            _buildPillarCard(
                              icon: Icons.account_tree_rounded,
                              iconColor: VelvetColors.coralPeach,
                              title: 'Projects — 6-stage build pipeline',
                              desc: 'Backlog → Sprint → In Progress → QA → Security → Done. Drag cards between stages. GitHub sync optional.',
                            ),
                            const SizedBox(height: 10),
                            _buildPillarCard(
                              icon: Icons.auto_stories_rounded,
                              iconColor: VelvetColors.periwinkle,
                              title: 'Research — papers & notes vault',
                              desc: 'Add a paper URL or write notes. Markdown & LaTeX supported. Full-text search across all your docs.',
                            ),
                            const SizedBox(height: 10),
                            _buildPillarCard(
                              icon: Icons.work_rounded,
                              iconColor: VelvetColors.mint,
                              title: 'Job Tracker — Applied to Offer',
                              desc: 'Applied → Shortlisted → Interview → Offer. ATS keyword matcher, AI mock interviews & LPA calculator built in.',
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Slide 3: Security & Sync + Interactive Tumbler Game
                    _buildSlide(
                      badge: 'SECURITY',
                      title: 'Zero-Knowledge Backups',
                      subtitle: 'Encrypted Google Drive cloud sync & BYOK AI',
                      child: SingleChildScrollView(
                        physics: const BouncingScrollPhysics(),
                        child: Column(
                          children: [
                            const SizedBox(height: 12),

                            Container(
                              width: 64,
                              height: 64,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: VelvetColors.coralPeach.withValues(alpha: 0.15),
                                border: Border.all(color: VelvetColors.coralPeach, width: 2),
                              ),
                              child: const Icon(Icons.cloud_sync_rounded, size: 34, color: VelvetColors.coralPeach),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              'Your Data Remains Yours Alone',
                              style: TextStyle(
                                fontFamily: GoogleFonts.ubuntu().fontFamily,
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: VelvetColors.textPrimary(context),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Pariyojana operates without central servers. Backups are stored in your own Google Drive isolated AppData folder, encrypted with your personal AES session keys wrapped via RSA-2048 before ever leaving your phone.',
                              style: TextStyle(
                                fontFamily: GoogleFonts.ubuntu().fontFamily,
                                fontSize: 12.5,
                                color: VelvetColors.textSecondary(context),
                                height: 1.45,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 14),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                              decoration: BoxDecoration(
                                color: VelvetColors.surface(context),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: VelvetColors.border(context)),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(Icons.verified_user_rounded, size: 16, color: VelvetColors.coralPeach),
                                  const SizedBox(width: 8),
                                  Text(
                                    'RSA-2048 Session Key Wrapping Enabled',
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
                          ],
                        ),
                      ),
                    ),

                    // Slide 4: Sacred Gita Guidance + Interactive Dharma Chakra Game
                    _buildSlide(
                      badge: 'PHILOSOPHY',
                      title: 'Bhagavad Gita Wisdom',
                      subtitle: 'Eternal guiding principles for duty & focus',
                      child: SingleChildScrollView(
                        physics: const BouncingScrollPhysics(),
                        child: Column(
                          children: [
                            const SizedBox(height: 6),

                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: isDark ? const Color(0xFF1E293B) : Colors.white,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: VelvetColors.periwinkle.withValues(alpha: isDark ? 0.5 : 0.6),
                                  width: 1.5,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: VelvetColors.periwinkle.withValues(alpha: isDark ? 0.2 : 0.08),
                                    blurRadius: 10,
                                    offset: const Offset(0, 3),
                                  ),
                                ],
                              ),
                              child: Column(
                                children: [
                                  Text(
                                    'कर्मण्येवाधिकारस्ते मा फलेषु कदाचन।\nमा कर्मफलहेतुर्भूर्मा ते सङ्गोऽस्त्वकर्मणि॥',
                                    style: TextStyle(
                                      fontFamily: GoogleFonts.ubuntu().fontFamily,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.bold,
                                      color: isDark ? const Color(0xFFC7D2FE) : VelvetColors.periwinkle,
                                      height: 1.4,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    '“You have a right to perform your prescribed duties, but you are not entitled to the results of your actions. Never consider yourself the cause of results, nor be attached to inaction.” — Bhagavad Gita (2.47)',
                                    style: TextStyle(
                                      fontFamily: GoogleFonts.ubuntu().fontFamily,
                                      fontSize: 11.5,
                                      fontStyle: FontStyle.italic,
                                      color: isDark ? const Color(0xFFCBD5E1) : const Color(0xFF475569),
                                      height: 1.35,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 10),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: isDark ? const Color(0xFF064E3B).withValues(alpha: 0.35) : const Color(0xFFECFDF5),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: const Color(0xFF10B981), width: 1.5),
                              ),
                              child: Column(
                                children: [
                                  Text(
                                    'योगः कर्मसु कौशलम्॥',
                                    style: TextStyle(
                                      fontFamily: GoogleFonts.ubuntu().fontFamily,
                                      fontSize: 15,
                                      fontWeight: FontWeight.bold,
                                      color: isDark ? const Color(0xFFA7F3D0) : const Color(0xFF047857),
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '“Yogaḥ karmasu kauśalam — Excellence in action is true Yoga (BG 2.50). Work with total dedication without anxiety for outcomes.”',
                                    style: TextStyle(
                                      fontFamily: GoogleFonts.ubuntu().fontFamily,
                                      fontSize: 11.5,
                                      fontStyle: FontStyle.italic,
                                      color: isDark ? const Color(0xFF6EE7B7) : const Color(0xFF065F46),
                                      fontWeight: FontWeight.w600,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Slide 5: Power Controls & Shortcuts + Interactive Reflex Game
                    _buildSlide(
                      badge: 'POWER CONTROLS',
                      title: 'Launcher & Sound Engine',
                      subtitle: 'Quick navigation & Vadya music player',
                      child: SingleChildScrollView(
                        physics: const BouncingScrollPhysics(),
                        child: Column(
                          children: [
                            const SizedBox(height: 6),

                            _buildShortcutCard(
                              icon: Icons.bolt_rounded,
                              color: VelvetColors.coralPeach,
                              title: 'Cyber Command Launcher',
                              desc: 'Tap the top search bar or quick action pill anywhere in the app to jump to projects, search ideas, or launch tools.',
                            ),
                            const SizedBox(height: 10),
                            _buildShortcutCard(
                              icon: Icons.music_note_rounded,
                              color: VelvetColors.periwinkle,
                              title: 'Vadya Audio Player',
                              desc: 'Ambient focus music player in Settings to power your deep work sessions.',
                            ),
                            const SizedBox(height: 10),
                            _buildShortcutCard(
                              icon: Icons.touch_app_rounded,
                              color: VelvetColors.mint,
                              title: 'Dynamic Floating Island',
                              desc: 'Floating bottom navigation island with haptic feedback & quick capture triggers.',
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 12),

              // Bottom Navigation: Page Dots, Back & Next / Get Started Buttons
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Row(
                  children: [
                    // Back button (visible when not on first page)
                    if (_currentPage > 0)
                      TextButton(
                        onPressed: () {
                          haptic.lightTap();
                          _pageController.previousPage(
                            duration: const Duration(milliseconds: 300),
                            curve: Curves.easeInOut,
                          );
                        },
                        style: TextButton.styleFrom(
                          foregroundColor: isDark ? Colors.white70 : const Color(0xFF64748B),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.arrow_back_rounded, size: 16),
                            const SizedBox(width: 4),
                            Text(
                              'Back',
                              style: GoogleFonts.ubuntu(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      const SizedBox(width: 48),

                    // Page Dots Indicator
                    Expanded(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(_totalPages, (index) {
                          final isSelected = _currentPage == index;
                          return AnimatedContainer(
                            duration: const Duration(milliseconds: 250),
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            width: isSelected ? 20 : 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? VelvetColors.coralPeach
                                  : (isDark ? Colors.white24 : const Color(0xFFCBD5E1)),
                              borderRadius: BorderRadius.circular(4),
                            ),
                          );
                        }),
                      ),
                    ),

                    // Next or Get Started Button
                    ElevatedButton(
                      onPressed: () async {
                        await haptic.mediumImpact();
                        if (_currentPage < _totalPages - 1) {
                          // ── Polish 5: Spring-Physics Page Transition Curve ───
                          await _pageController.nextPage(
                            duration: const Duration(milliseconds: 380),
                            curve: Curves.easeOutBack,
                          );
                        } else {
                          await _completeSetup();
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: VelvetColors.coralPeach,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _currentPage < _totalPages - 1 ?'Next' : 'Get Started',
                            style: GoogleFonts.ubuntu(
                              fontSize: 13.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          if (_currentPage < _totalPages - 1) ...[
                            const SizedBox(width: 4),
                            const Icon(Icons.arrow_forward_rounded, size: 15),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSlide({
    required String badge,
    required String title,
    required String subtitle,
    required Widget child,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(
              color: VelvetColors.coralPeach.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: VelvetColors.coralPeach.withValues(alpha: 0.4)),
            ),
            child: Text(
              badge,
              style: TextStyle(
                fontFamily: GoogleFonts.ubuntu().fontFamily,
                fontSize: 10,
                fontWeight: FontWeight.w900,
                color: VelvetColors.coralPeach,
                letterSpacing: 1.2,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            title,
            style: TextStyle(
              fontFamily: GoogleFonts.ubuntu().fontFamily,
              fontSize: 20,
              fontWeight: FontWeight.w900,
              color: isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A),
              letterSpacing: -0.5,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: TextStyle(
              fontFamily: GoogleFonts.ubuntu().fontFamily,
              fontSize: 12,
              color: VelvetColors.textSecondary(context),
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          Expanded(child: child),
        ],
      ),
    );
  }

  Widget _buildPillarCard({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String desc,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ClayCard(
      color: isDark ? const Color(0xFF1E293B) : Colors.white,
      borderRadius: 18,
      depth: 4,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: iconColor, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontFamily: GoogleFonts.ubuntu().fontFamily,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    desc,
                    style: TextStyle(
                      fontFamily: GoogleFonts.ubuntu().fontFamily,
                      fontSize: 11.5,
                      color: VelvetColors.textSecondary(context),
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildShortcutCard({
    required IconData icon,
    required Color color,
    required String title,
    required String desc,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ClayCard(
      color: isDark ? const Color(0xFF1E293B) : Colors.white,
      borderRadius: 18,
      depth: 4,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontFamily: GoogleFonts.ubuntu().fontFamily,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    desc,
                    style: TextStyle(
                      fontFamily: GoogleFonts.ubuntu().fontFamily,
                      fontSize: 11.5,
                      color: VelvetColors.textSecondary(context),
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWhimsicalSaturn() {
    return SizedBox(
      width: 50,
      height: 50,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Transform.rotate(
            angle: -0.35,
            child: Container(
              width: 48,
              height: 16,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFFFACC15), width: 3),
              ),
            ),
          ),
          Container(
            width: 32,
            height: 32,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Color(0xFF4ADE80),
            ),
            child: Center(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(width: 3, height: 3, decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF1E293B))),
                  const SizedBox(width: 6),
                  Container(width: 3, height: 3, decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF1E293B))),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWhimsicalCoral() {
    return Container(
      width: 34,
      height: 34,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        color: Color(0xFFFB7185),
      ),
      child: Center(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(width: 3, height: 3, decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white)),
            const SizedBox(width: 5),
            Container(width: 3, height: 3, decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white)),
          ],
        ),
      ),
    );
  }

  Widget _buildWhimsicalYellowWithGlasses() {
    return Container(
      width: 36,
      height: 36,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        color: Color(0xFFFBBF24),
      ),
      child: Center(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFF1E293B), width: 1.5),
              ),
            ),
            Container(width: 2, height: 1.5, color: const Color(0xFF1E293B)),
            Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFF1E293B), width: 1.5),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWhimsicalBlue() {
    return Container(
      width: 34,
      height: 34,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        color: Color(0xFF38BDF8),
      ),
      child: Center(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(width: 3, height: 3, decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white)),
            const SizedBox(width: 5),
            Container(width: 3, height: 3, decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white)),
          ],
        ),
      ),
    );
  }

  /// Row used by the "Start Here" slide — emoji pill + tab name + one-action desc.
  Widget _buildStartHereTabRow({
    required String emoji,
    required String label,
    required String action,
    required Color color,
    required bool isDark,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: isDark ? 0.12 : 0.07),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: isDark ? 0.4 : 0.3)),
      ),
      child: Row(
        children: [
          ProfessionalIcon(emoji, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontFamily: GoogleFonts.ubuntu().fontFamily,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: color,
                    letterSpacing: 0.2,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  action,
                  style: TextStyle(
                    fontFamily: GoogleFonts.ubuntu().fontFamily,
                    fontSize: 11.5,
                    color: isDark ? const Color(0xFFCBD5E1) : const Color(0xFF475569),
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
