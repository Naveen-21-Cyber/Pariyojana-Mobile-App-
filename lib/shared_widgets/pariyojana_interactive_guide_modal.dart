import 'dart:ui';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'professional_icon.dart';

class PariyojanaInteractiveGuideModal extends StatefulWidget {
  final int initialStep;
  const PariyojanaInteractiveGuideModal({super.key, this.initialStep = 0});

  static Future<void> show(BuildContext context, {int initialStep = 0}) {
    HapticFeedback.mediumImpact();
    return showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Dismiss Spotlight Guide',
      barrierColor: Colors.transparent,
      transitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (context, anim1, anim2) => PariyojanaInteractiveGuideModal(
        initialStep: initialStep,
      ),
      transitionBuilder: (context, anim1, anim2, child) {
        return FadeTransition(
          opacity: CurvedAnimation(parent: anim1, curve: Curves.easeOutCubic),
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.94, end: 1.0).animate(
              CurvedAnimation(parent: anim1, curve: Curves.easeOutBack),
            ),
            child: child,
          ),
        );
      },
    );
  }

  @override
  State<PariyojanaInteractiveGuideModal> createState() =>
      _PariyojanaInteractiveGuideModalState();
}

class _PariyojanaInteractiveGuideModalState
    extends State<PariyojanaInteractiveGuideModal>
    with SingleTickerProviderStateMixin {
  late int _currentStep;
  late AnimationController _pulseController;
  late Animation<double> _glowAnimation;

  // ── Live Interactive States inside the Spotlight ──────────────────────────
  // Step 1: Vault
  bool _isRecording = false;
  String _activeVaultAction = 'dictate';

  // Step 2: Projects
  int _selectedProjectStage = 2; // 0: Backlog, 1: Sprint, 2: QA Verify, 3: Deploy

  // Step 3: Research
  int _citationCount = 142;
  bool _showProofDetails = false;

  // Step 4: Jobs
  bool _showTaxBreakdown = false;

  // Step 5: Security
  bool _gateArmed = true;

  final List<Map<String, dynamic>> _steps = [
    {
      'tag': 'Idea Vault',
      'icon': Icons.lightbulb_rounded,
      'emoji': 'FAST',
      'title': 'Sovereign Idea Vault & Rapid Capture',
      'meta': 'Offline Voice Dictation • AES-256 Sandbox',
      'desc':
          'Capture fleeting thoughts before they fade. Dictate voice notes with local speech recognition, attach whiteboard photo brainstorms, schedule temple bell chime reminders, and auto-triage raw thoughts directly into Projects or Research.',
      'previewTitle': 'Capture Fleeting Thoughts & Audio Memos',
      'previewSubtitle': 'Local neural speech transcription & instant photo tagging',
      'previewBadge': 'IDEA VAULT',
      'previewIcon': Icons.mic_rounded,
      'color': const Color(0xFFF97316), // Coral Orange
      'type': 'vault',
    },
    {
      'tag': 'Project Tracker',
      'icon': Icons.layers_rounded,
      'emoji': 'GO',
      'title': '6-Stage Project Lifecycle & Tech Matrix',
      'meta': 'Kanban & List • 7-Layer Architecture Synergy',
      'desc':
          'Track milestones across Backlog, Sprint Planning, In Progress, QA, and Deployment. Architect your technology stack across 7 layers (Frontend, Desktop GUI, Web, Backend, Database, Auth, AI) with real-time architecture compatibility scoring.',
      'previewTitle': '6-Stage Pipeline & 7-Layer Matrix',
      'previewSubtitle': 'Kanban execution, milestone checklists & subfolder trees',
      'previewBadge': 'PROJECT TRACKER',
      'previewIcon': Icons.view_kanban_rounded,
      'color': const Color(0xFF10B981), // Emerald Green
      'type': 'projects',
    },
    {
      'tag': 'Research Lab',
      'icon': Icons.science_rounded,
      'emoji': 'LAB',
      'title': 'Academic Research & PDF Intelligence',
      'meta': 'arXiv & SSRN Intelligence • PDF Annotator',
      'desc':
          'Catalog technical papers, benchmark post-quantum cryptography (Kyber-1024), track citation velocity, and analyze complex literature with AI summaries and multi-color PDF markup—all stored securely on-device.',
      'previewTitle': 'Academic Papers & PQC Kyber-1024 Sandbox',
      'previewSubtitle': 'Citation graph tracking, PDF annotation canvas & arXiv synopses',
      'previewBadge': 'RESEARCH LAB',
      'previewIcon': Icons.menu_book_rounded,
      'color': const Color(0xFF818CF8), // Indigo / Lavender
      'type': 'research',
    },
    {
      'tag': 'Job Pipeline',
      'icon': Icons.work_rounded,
      'emoji': 'JOB',
      'title': 'Career Funnel, Resume Matcher & Tax Math',
      'meta': 'Recruitment Pipeline • LPA In-Hand Projector',
      'desc':
          'Navigate recruitment from Saved through Offer. Compare resumes against job descriptions with AI keyword gap matching, simulate technical interviews, and calculate monthly in-hand compensation with the interactive Indian LPA tax slab model.',
      'previewTitle': 'Recruitment Pipeline & LPA Tax Modeler',
      'previewSubtitle': 'AI CV gap analyzer, company dossiers & take-home calculations',
      'previewBadge': 'CAREER PIPELINE',
      'previewIcon': Icons.business_center_rounded,
      'color': const Color(0xFF06B6D4), // Cyan
      'type': 'jobs',
    },
    {
      'tag': 'Security & Privacy',
      'icon': Icons.shield_rounded,
      'emoji': 'SEC',
      'title': 'Zero-Knowledge Cryptography & Biometric Gate',
      'meta': 'SQLCipher + Drift • Enhanced Settings Privacy',
      'desc':
          'Every record is encrypted at rest using hardware-backed AES-256. Activate Screen Privacy (FLAG_SECURE) to block recordings, protect confidential notes inside the Secret Vault, and arm the Settings Biometric Gate for total physical privacy.',
      'previewTitle': 'Zero-Knowledge Hardware Enclave & Privacy Gate',
      'previewSubtitle': 'SQLCipher database encryption, FLAG_SECURE & biometric gate',
      'previewBadge': 'SOVEREIGN SECURITY',
      'previewIcon': Icons.security_rounded,
      'color': const Color(0xFF8B5CF6), // Neon Violet
      'type': 'security',
    },
  ];

  @override
  void initState() {
    super.initState();
    _currentStep = widget.initialStep.clamp(0, _steps.length - 1);
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);

    _glowAnimation = Tween<double>(begin: 0.35, end: 0.85).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  void _next() {
    HapticFeedback.lightImpact();
    if (_currentStep < _steps.length - 1) {
      setState(() => _currentStep++);
    } else {
      Navigator.of(context).pop();
    }
  }

  void _back() {
    HapticFeedback.lightImpact();
    if (_currentStep > 0) {
      setState(() => _currentStep--);
    }
  }

  void _jumpTo(int index) {
    if (index >= 0 && index < _steps.length) {
      HapticFeedback.selectionClick();
      setState(() => _currentStep = index);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final totalSteps = _steps.length;
    final step = _steps[_currentStep];
    final isLast = _currentStep == totalSteps - 1;
    final stepColor = step['color'] as Color;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          // ── Backdrop Blur covering everything else on screen ───────────────
          Positioned.fill(
            child: GestureDetector(
              onTap: () => Navigator.of(context).pop(),
              behavior: HitTestBehavior.opaque,
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                child: Container(
                  color: Colors.black.withValues(alpha: isDark ? 0.75 : 0.62),
                ),
              ),
            ),
          ),

          // ── Central Spotlight & Explanation Experience ───────────────────────
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                physics: const BouncingScrollPhysics(),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // ── 1. The Isolated & Highlighted Target Feature Object ──────
                    AnimatedBuilder(
                      animation: _glowAnimation,
                      builder: (context, _) => _buildHighlightedTargetObject(
                        context,
                        isDark,
                        step,
                        stepColor,
                        _glowAnimation.value,
                      ),
                    ),

                    const SizedBox(height: 14),

                    // ── 2. The Side-by-Side / Adjacent Explanation Card ──────────
                    _buildExplanationCard(
                      context,
                      isDark,
                      step,
                      stepColor,
                      totalSteps,
                      isLast,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Builds the isolated, razor-sharp highlighted target feature with the
  /// signature neon violet reticle and pulsating glowing aura.
  Widget _buildHighlightedTargetObject(
    BuildContext context,
    bool isDark,
    Map<String, dynamic> step,
    Color stepColor,
    double glowIntensity,
  ) {
    const neonViolet = Color(0xFF8B5CF6);

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0F172A) : Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: neonViolet, // Neon Violet Reticle
          width: 2.6,
        ),
        boxShadow: [
          BoxShadow(
            color: neonViolet.withValues(alpha: glowIntensity),
            blurRadius: 24 * glowIntensity,
            spreadRadius: 2.5 * glowIntensity,
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.5 : 0.15),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row of the Highlighted Feature
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: stepColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: stepColor.withValues(alpha: 0.3)),
                ),
                child: Text(
                  step['previewBadge'] as String,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: stepColor,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.green.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(
                        color: Colors.green,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      'ACTIVE FEATURE',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                        color: Colors.green,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),
          // Dynamic Feature Content based on pillar type (Truly Interactive)
          _buildPillarSpecificWidget(step['type'] as String, isDark, stepColor),
        ],
      ),
    );
  }

  /// Builds authentic, rich, and truly interactive feature components tailored to each pillar
  Widget _buildPillarSpecificWidget(String type, bool isDark, Color stepColor) {
    switch (type) {
      case 'vault':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                GestureDetector(
                  onTap: () {
                    HapticFeedback.heavyImpact();
                    setState(() {
                      _isRecording = !_isRecording;
                      _activeVaultAction = 'dictate';
                    });
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: _isRecording
                          ? Colors.redAccent.withValues(alpha: 0.2)
                          : stepColor.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: _isRecording ? Colors.redAccent : stepColor.withValues(alpha: 0.4),
                        width: 1.5,
                      ),
                    ),
                    child: Center(
                      child: Icon(
                        _isRecording ? Icons.stop_rounded : Icons.mic_rounded,
                        color: _isRecording ? Colors.redAccent : stepColor,
                        size: 26,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _isRecording ? 'Listening & Transcribing...' : 'Capture Fleeting Thoughts & Audio Memos',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: isDark ? Colors.white : const Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(height: 4),
                      if (_isRecording)
                        Row(
                          children: [
                            const Text('REC 00:04', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.redAccent)),
                            const SizedBox(width: 8),
                            Expanded(child: _buildSoundwaveVisualizer()),
                          ],
                        )
                      else
                        Text(
                          'Tap mic to test live voice dictation',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 11,
                            color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                _buildInteractiveActionBadge('Dictate', 'dictate', stepColor, isDark),
                const SizedBox(width: 6),
                _buildInteractiveActionBadge('Photo', 'photo', Colors.orange, isDark),
                const SizedBox(width: 6),
                _buildInteractiveActionBadge('AI Triage', 'triage', const Color(0xFFA855F7), isDark),
              ],
            ),
            if (_activeVaultAction == 'triage') ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFFA855F7).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFA855F7).withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.auto_awesome_rounded, size: 14, color: Color(0xFFA855F7)),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'AI Auto-Triage: Categorized to #research • Priority: High',
                        style: GoogleFonts.ubuntu(fontSize: 10.5, fontWeight: FontWeight.bold, color: const Color(0xFFA855F7)),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        );

      case 'projects':
        final stages = ['Backlog', 'Planning', 'QA Verify', 'Deploy'];
        final stageColors = [Colors.grey, Colors.amber, Colors.blue, stepColor];
        final progress = (_selectedProjectStage + 1) / stages.length;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: stepColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(Icons.view_kanban_rounded, color: stepColor, size: 24),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Modular Lifecycle & Architecture Matrix',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: isDark ? Colors.white : const Color(0xFF0F172A),
                        ),
                      ),
                      Text(
                        'Tap a stage below to simulate sprint delivery',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 11,
                          color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // Interactive 4-stage pills
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (int i = 0; i < stages.length; i++)
                  GestureDetector(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _selectedProjectStage = i);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: _selectedProjectStage == i
                            ? stageColors[i].withValues(alpha: 0.25)
                            : (isDark ? Colors.white.withValues(alpha: 0.05) : const Color(0xFFF1F5F9)),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: _selectedProjectStage == i ? stageColors[i] : Colors.transparent,
                          width: 1.5,
                        ),
                      ),
                      child: Text(
                        stages[i],
                        style: GoogleFonts.ubuntu(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: _selectedProjectStage == i
                              ? (isDark ? Colors.white : stageColors[i])
                              : (isDark ? Colors.white60 : Colors.black54),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            // Animated Progress bar & Synergy
            Row(
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: progress,
                      backgroundColor: isDark ? Colors.white10 : const Color(0xFFE2E8F0),
                      valueColor: AlwaysStoppedAnimation<Color>(stageColors[_selectedProjectStage]),
                      minHeight: 6,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  '${(progress * 100).toInt()}% • 98% Synergy',
                  style: GoogleFonts.ubuntu(
                    fontSize: 10.5,
                    fontWeight: FontWeight.bold,
                    color: stepColor,
                  ),
                ),
              ],
            ),
          ],
        );

      case 'research':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    color: stepColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(Icons.menu_book_rounded, color: stepColor, size: 26),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Deep Academic Literature & LaTeX Viewer',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: isDark ? Colors.white : const Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Tap paper card to toggle citation proof details',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 11,
                          color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                GestureDetector(
                  onTap: () {
                    HapticFeedback.lightImpact();
                    setState(() => _showProofDetails = !_showProofDetails);
                  },
                  child: _buildMiniBadge('Kyber-1024 PQC', const Color(0xFF10B981), isDark),
                ),
                const SizedBox(width: 6),
                GestureDetector(
                  onTap: () {
                    HapticFeedback.lightImpact();
                    setState(() => _citationCount++);
                  },
                  child: _buildMiniBadge('Citations: $_citationCount +', stepColor, isDark),
                ),
                const Spacer(),
                Text(
                  'Tap to Cite +',
                  style: GoogleFonts.ubuntu(fontSize: 10, fontWeight: FontWeight.bold, color: stepColor),
                ),
              ],
            ),
            if (_showProofDetails) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: stepColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: stepColor.withValues(alpha: 0.3)),
                ),
                child: Text(
                  'Lattice security proof: Module-LWE hard instance (NIST Round 3 Final)',
                  style: GoogleFonts.ubuntu(fontSize: 10, fontStyle: FontStyle.italic, color: isDark ? Colors.white70 : const Color(0xFF334155)),
                ),
              ),
            ],
          ],
        );

      case 'jobs':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: stepColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(Icons.business_center_rounded, color: stepColor, size: 24),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Recruitment Funnel & LPA Tax Projections',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: isDark ? Colors.white : const Color(0xFF0F172A),
                        ),
                      ),
                      Text(
                        'Tap badges below to toggle take-home tax math',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 11,
                          color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                _buildMiniBadge('Interview: Google', Colors.blue, isDark),
                const SizedBox(width: 6),
                GestureDetector(
                  onTap: () {
                    HapticFeedback.lightImpact();
                    setState(() => _showTaxBreakdown = !_showTaxBreakdown);
                  },
                  child: _buildMiniBadge('₹48 LPA (Tap for Math)', Colors.purple, isDark),
                ),
                const SizedBox(width: 6),
                _buildMiniBadge('96% ATS Fit', Colors.green, isDark),
              ],
            ),
            if (_showTaxBreakdown) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.purple.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.purple.withValues(alpha: 0.3)),
                ),
                child: Text(
                  '₹48 LPA In-Hand: ~₹3,12,000/mo after standard New Tax Regime deductions.',
                  style: GoogleFonts.ubuntu(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.purple.shade400),
                ),
              ),
            ],
          ],
        );

      case 'security':
      default:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                GestureDetector(
                  onTap: () {
                    HapticFeedback.heavyImpact();
                    setState(() => _gateArmed = !_gateArmed);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      color: _gateArmed
                          ? stepColor.withValues(alpha: 0.18)
                          : Colors.grey.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: _gateArmed ? stepColor : Colors.grey,
                        width: 1.5,
                      ),
                    ),
                    child: Icon(
                      _gateArmed ? Icons.security_rounded : Icons.lock_open_rounded,
                      color: _gateArmed ? stepColor : Colors.grey,
                      size: 26,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Hardware Enclave & Anti-Forensics Guard',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: isDark ? Colors.white : const Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        _gateArmed
                            ? 'Biometric Gate Armed: Tap shield to toggle'
                            : 'Biometric Gate Disarmed: Tap shield to arm',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 11,
                          color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: _gateArmed,
                  activeThumbColor: stepColor,
                  onChanged: (val) {
                    HapticFeedback.lightImpact();
                    setState(() => _gateArmed = val);
                  },
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                _buildMiniBadge('SQLCipher AES-256', stepColor, isDark),
                const SizedBox(width: 6),
                _buildMiniBadge(
                  _gateArmed ?'Biometric Gate: ARMED' : 'Biometric Gate: OFF',
                  _gateArmed ? Colors.teal : Colors.grey,
                  isDark,
                ),
              ],
            ),
          ],
        );
    }
  }

  Widget _buildSoundwaveVisualizer() {
    return Row(
      children: List.generate(12, (index) {
        final height = (index % 3 + 1) * 5.0 + (math.Random().nextInt(8));
        return Container(
          width: 3,
          height: height,
          margin: const EdgeInsets.symmetric(horizontal: 1.5),
          decoration: BoxDecoration(
            color: Colors.redAccent,
            borderRadius: BorderRadius.circular(2),
          ),
        );
      }),
    );
  }

  Widget _buildInteractiveActionBadge(
    String label,
    String actionKey,
    Color color,
    bool isDark,
  ) {
    final isSelected = _activeVaultAction == actionKey;
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _activeVaultAction = actionKey);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected ? color.withValues(alpha: 0.25) : color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? color : color.withValues(alpha: 0.3),
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Text(
          label,
          style: GoogleFonts.ubuntu(
            fontSize: 10,
            fontWeight: FontWeight.bold,
            color: isDark ? Colors.white : color,
          ),
        ),
      ),
    );
  }

  Widget _buildMiniBadge(String label, Color color, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Text(
        label,
        style: GoogleFonts.ubuntu(
          fontSize: 9.5,
          fontWeight: FontWeight.bold,
          color: isDark ? Colors.white.withValues(alpha: 0.9) : color,
        ),
      ),
    );
  }

  /// Builds the side-by-side / adjacent card that tells what the feature does
  Widget _buildExplanationCard(
    BuildContext context,
    bool isDark,
    Map<String, dynamic> step,
    Color stepColor,
    int totalSteps,
    bool isLast,
  ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0F172A) : Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: isDark ? Colors.white12 : const Color(0xFFE2E8F0),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.08),
            blurRadius: 28,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top Row: Step Pill + Dot + Category Pill + Close Button X
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF312E81).withValues(alpha: 0.5)
                      : const Color(0xFFEDE9FE),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  'STEP ${_currentStep + 1} OF $totalSteps',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                    color: isDark
                        ? const Color(0xFFA5B4FC)
                        : const Color(0xFF7C3AED),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 5,
                height: 5,
                decoration: BoxDecoration(
                  color: isDark ? Colors.white30 : const Color(0xFF94A3B8),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.06)
                        : const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    step['tag'] as String,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: isDark
                          ? const Color(0xFFCBD5E1)
                          : const Color(0xFF475569),
                    ),
                  ),
                ),
              ),
              const Spacer(),
              GestureDetector(
                onTap: () {
                  HapticFeedback.lightImpact();
                  Navigator.of(context).pop();
                },
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.06)
                        : const Color(0xFFF1F5F9),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.close_rounded,
                    size: 16,
                    color: isDark ? Colors.white70 : const Color(0xFF64748B),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // Squircle Icon + Title + Architecture Subtitle
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF1E293B)
                      : const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isDark ? Colors.white12 : const Color(0xFFE2E8F0),
                  ),
                ),
                child: Center(
                  child: ProfessionalIcon(
                    step['emoji'] as String,
                    size: 22,
                    color: step['color'] as Color,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      step['title'] as String,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.2,
                        color: isDark ? Colors.white : const Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      step['meta'] as String,
                      style: GoogleFonts.ubuntu(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: stepColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // Detailed Body Paragraph
          Text(
            step['desc'] as String,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 12.5,
              height: 1.5,
              color: isDark ? const Color(0xFFCBD5E1) : const Color(0xFF475569),
            ),
          ),

          const SizedBox(height: 18),

          // 'JUMP TO FEATURE: 1 2 3 4 5' Interactive Buttons
          Row(
            children: [
              Text(
                'JUMP TO FEATURE:',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                  color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                ),
              ),
              const Spacer(),
              for (int i = 0; i < totalSteps; i++) ...[
                _buildJumpCircle(i, _currentStep == i, isDark),
                if (i < totalSteps - 1) const SizedBox(width: 6),
              ],
            ],
          ),

          const SizedBox(height: 18),

          // Bottom Action Bar: 'Skip Tour'on left, '< Back'and'Next >' / 'Finish'on right
          Row(
            children: [
              TextButton(
                onPressed: () {
                  HapticFeedback.lightImpact();
                  Navigator.of(context).pop();
                },
                style: TextButton.styleFrom(
                  foregroundColor:
                      isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                ),
                child: Text(
                  'Skip Tour',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const Spacer(),
              if (_currentStep > 0) ...[
                OutlinedButton.icon(
                  onPressed: _back,
                  style: OutlinedButton.styleFrom(
                    foregroundColor:
                        isDark ? Colors.white : const Color(0xFF0F172A),
                    side: BorderSide(
                      color: isDark ? Colors.white24 : const Color(0xFFCBD5E1),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 10),
                  ),
                  icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 12),
                  label: Text(
                    'Back',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              ElevatedButton(
                onPressed: _next,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0F172A), // Dark pill
                  foregroundColor: Colors.white,
                  elevation: 2,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      isLast ? 'Finish' : 'Next',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Icon(
                      isLast ? Icons.check_rounded : Icons.arrow_forward_ios_rounded,
                      size: 13,
                      color: Colors.white,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildJumpCircle(int index, bool isSelected, bool isDark) {
    return GestureDetector(
      onTap: () => _jumpTo(index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: isSelected
              ? const Color(0xFF0F172A)
              : (isDark ? const Color(0xFF0A0A0C) : const Color(0xFFF1F5F9)),
          shape: BoxShape.circle,
          border: Border.all(
            color: isSelected
                ? const Color(0xFF8B5CF6)
                : (isDark ? Colors.white10 : const Color(0xFFE2E8F0)),
            width: isSelected ? 1.5 : 1,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: const Color(0xFF8B5CF6).withValues(alpha: 0.4),
                    blurRadius: 8,
                  ),
                ]
              : null,
        ),
        child: Center(
          child: Text(
            '${index + 1}',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: isSelected
                  ? Colors.white
                  : (isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B)),
            ),
          ),
        ),
      ),
    );
  }
}
