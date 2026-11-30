import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/haptics/haptic_service.dart';
import 'professional_icon.dart';

class _OrbitPerson {
  final String name;
  final String subtitle;
  final String time;
  final String avatarText;
  final Color avatarColor;
  final String badgeEmoji;
  final Color badgeColor;
  final String notificationMessage;

  const _OrbitPerson({
    required this.name,
    required this.subtitle,
    required this.time,
    required this.avatarText,
    required this.avatarColor,
    required this.badgeEmoji,
    required this.badgeColor,
    required this.notificationMessage,
  });
}

class InspirationOrbitSheet extends StatefulWidget {
  const InspirationOrbitSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const InspirationOrbitSheet(),
    );
  }

  static Future<void> reset() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('pariyojana_pre_vault_orbit_shown_v2');
  }

  static Future<void> showPreVaultIfNeeded(BuildContext context) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final alreadyShown = prefs.getBool('pariyojana_pre_vault_orbit_shown_v2') ?? false;
      if (!alreadyShown && context.mounted) {
        await showModalBottomSheet(
          context: context,
          useRootNavigator: true,
          isScrollControlled: true,
          backgroundColor: Colors.transparent,
          builder: (context) => const InspirationOrbitSheet(),
        );
        final p = await SharedPreferences.getInstance();
        await p.setBool('pariyojana_pre_vault_orbit_shown_v2', true);
      }
    } catch (_) {}
  }

  @override
  State<InspirationOrbitSheet> createState() => _InspirationOrbitSheetState();
}

class _InspirationOrbitSheetState extends State<InspirationOrbitSheet>
    with SingleTickerProviderStateMixin {
  late final AnimationController _orbitCtrl;
  late List<_OrbitPerson> _shuffledPeers;
  int _currentPage = 0;
  final PageController _pageController = PageController();

  static const List<_OrbitPerson> _orbitPeers = [
    _OrbitPerson(
      name: 'Dr. Vikram Sarabhai',
      subtitle: 'ISRO Father • Cited Satellite Architecture in Research Vault',
      time: 'now',
      avatarText: 'VS',
      avatarColor: Color(0xFF1E3A8A),
      badgeEmoji: 'GO',
      badgeColor: Color(0xFF38BDF8),
      notificationMessage: 'Starred your Satellite Payload Architecture in Research Vault.',
    ),
    _OrbitPerson(
      name: 'Bob Thomas',
      subtitle: 'Father of Cybersecurity • Creator of Creeper & Network Security',
      time: '2m',
      avatarText: 'BT',
      avatarColor: Color(0xFF7C3AED),
      badgeEmoji: 'SEC',
      badgeColor: Color(0xFFA855F7),
      notificationMessage: 'Verified Zero-Knowledge SQLCipher AES-256 Vault defenses.',
    ),
    _OrbitPerson(
      name: 'Atal Bihari Vajpayee',
      subtitle: 'Statesman & Visionary • Architect of Modern India & Telecom Revolution',
      time: '14m',
      avatarText: 'AV',
      avatarColor: Color(0xFFEA580C),
      badgeEmoji: 'STAR',
      badgeColor: Color(0xFFF97316),
      notificationMessage: 'Echoed in Vault: "Victory belongs to persistent resolve and nation building."',
    ),
    _OrbitPerson(
      name: 'Dr. A.P.J. Abdul Kalam',
      subtitle: 'Missile Visionary • Ignited Youth Research Plan',
      time: '1h',
      avatarText: 'AK',
      avatarColor: Color(0xFFD97706),
      badgeEmoji: 'GO',
      badgeColor: Color(0xFFF59E0B),
      notificationMessage: 'Ignited your research note: "Dream is what doesn\'t let you sleep."',
    ),
    _OrbitPerson(
      name: 'Srinivasa Ramanujan',
      subtitle: 'Infinite Series • Partition Modular Forms in Ideas',
      time: '3h',
      avatarText: 'SR',
      avatarColor: Color(0xFF059669),
      badgeEmoji: 'MIND',
      badgeColor: Color(0xFF10B981),
      notificationMessage: 'Synthesized partition theory in your Idea Vault algorithms.',
    ),
    _OrbitPerson(
      name: 'Homi Bhabha',
      subtitle: 'Atomic Architect • Sovereign Tech in Projects',
      time: '5h',
      avatarText: 'HB',
      avatarColor: Color(0xFFDC2626),
      badgeEmoji: 'LAB',
      badgeColor: Color(0xFFEF4444),
      notificationMessage: 'Architected sovereign self-reliant tech milestone in Projects.',
    ),
    _OrbitPerson(
      name: 'Aryabhata',
      subtitle: 'Zero & Planetary Cycles • Orbit Mechanics in Vault',
      time: '1d',
      avatarText: 'AB',
      avatarColor: Color(0xFFEA580C),
      badgeEmoji: 'STAR',
      badgeColor: Color(0xFFF97316),
      notificationMessage: 'Mapped cosmic orbital cycles to your daily impact tracker.',
    ),
    _OrbitPerson(
      name: 'Linus Torvalds',
      subtitle: 'Creator of Linux & Git • Sovereign Kernel & Distributed Systems',
      time: '2d',
      avatarText: 'LT',
      avatarColor: Color(0xFF0F766E),
      badgeEmoji: 'DEV',
      badgeColor: Color(0xFF14B8A6),
      notificationMessage: 'Reviewed your Git pipeline: "Simplicity is prerequisite for reliability."',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _shuffledPeers = List<_OrbitPerson>.from(_orbitPeers)..shuffle();
    _orbitCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 24),
    )..repeat();
  }

  void _shufflePeers() {
    HapticService().turboPulse();
    setState(() {
      _shuffledPeers = List<_OrbitPerson>.from(_orbitPeers)..shuffle();
    });
  }

  @override
  void dispose() {
    _orbitCtrl.dispose();
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      height: MediaQuery.of(context).size.height * 0.90,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0A0F1D) : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(36)),
        border: Border.all(
          color: isDark ? Colors.white.withValues(alpha: 0.14) : const Color(0xFFE2E8F0),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.6 : 0.15),
            blurRadius: 36,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: Stack(
        children: [
          // ── Polish 1: Top Specular Highlight Hairline ───────────────────────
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
                    Colors.white.withValues(alpha: isDark ? 0.45 : 0.8),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          Column(
            children: [
              // Top Page Indicator & Close bar
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 16, 0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Two dots indicator
                    Row(
                      children: [
                        _buildDot(0),
                        const SizedBox(width: 6),
                        _buildDot(1),
                      ],
                    ),
                    GestureDetector(
                      onTap: () {
                        HapticService().springSnap();
                        Navigator.of(context).pop();
                      },
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: isDark ? Colors.white12 : const Color(0xFFF1F5F9),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: isDark ? Colors.white70 : const Color(0xFF64748B),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // PageView with Screen 1 and Screen 2
              Expanded(
                child: PageView(
                  controller: _pageController,
                  onPageChanged: (i) => setState(() => _currentPage = i),
                  children: [
                    _buildScreen1Orbit(context),
                    _buildScreen2Notifications(context),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDot(int index) {
    final active = _currentPage == index;
    return Builder(
      builder: (ctx) {
        final dark = Theme.of(ctx).brightness == Brightness.dark;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: active ? 22 : 7,
          height: 7,
          decoration: BoxDecoration(
            color: active
                ? (dark ? Colors.white : const Color(0xFF111827))
                : (dark ? Colors.white24 : const Color(0xFFE2E8F0)),
            borderRadius: BorderRadius.circular(4),
          ),
        );
      },
    );
  }

  // ────────────────────────────────────────────────────────────────────────────
  // SCREEN 1: "Inspired people" Orbit Ring (From Reg Login design.jpg - Left)
  // ────────────────────────────────────────────────────────────────────────────
  Widget _buildScreen1Orbit(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        children: [
          const Spacer(flex: 1),

          // Orbital System
          SizedBox(
            height: 320,
            width: double.infinity,
            child: AnimatedBuilder(
              animation: _orbitCtrl,
              builder: (context, child) {
                return Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.center,
                  children: [
                    // Concentric Elliptical Orbit Rings
                    CustomPaint(
                      size: const Size(300, 240),
                      painter: _OrbitRingPainter(),
                    ),

                    // Central Profile Avatar
                    Container(
                      width: 90,
                      height: 90,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        border: Border.all(color: const Color(0xFFE2E8F0), width: 2),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.10),
                            blurRadius: 20,
                            spreadRadius: 2,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(50),
                          child: Container(
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                colors: [Color(0xFF6366F1), Color(0xFFA855F7)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                            ),
                            child: const Center(
                              child: ProfessionalIcon(
                                'PRO',
                                size: 36,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),

                    // Orbiting Peep Avatars (8 rounded squircle avatars)
                    for (int i = 0; i < _shuffledPeers.length; i++)
                      _buildOrbitingAvatar(
                        index: i,
                        peer: _shuffledPeers[i],
                        angleProgress: _orbitCtrl.value,
                      ),
                  ],
                );
              },
            ),
          ),

          const Spacer(flex: 1),

          // Title: "Inspired Minds Orbit"
          Builder(
            builder: (ctx) {
              final dark = Theme.of(ctx).brightness == Brightness.dark;
              return Column(
                children: [
                  Text(
                    'Inspired Minds Orbit',
                    style: GoogleFonts.ubuntu(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      color: dark ? Colors.white : const Color(0xFF111827),
                      letterSpacing: -0.5,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Pioneering scientists, researchers & innovators inspiring your ideas, projects, and research.',
                    style: GoogleFonts.ubuntu(
                      fontSize: 14.5,
                      height: 1.4,
                      color: dark ? const Color(0xFF94A3B8) : const Color(0xFF6B7280),
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              );
            },
          ),

          const Spacer(flex: 2),

          // Black Pill Button: "Explore Peer Innovations"
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () {
                HapticFeedback.mediumImpact();
                _pageController.animateToPage(
                  1,
                  duration: const Duration(milliseconds: 350),
                  curve: Curves.easeInOut,
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF111827),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(32),
                ),
                elevation: 0,
              ),
              child: Text(
                'Explore Peer Innovations',
                style: GoogleFonts.ubuntu(
                  fontWeight: FontWeight.bold,
                  fontSize: 15.5,
                ),
              ),
            ),
          ),

          const SizedBox(height: 8),

          // Quick skip button: "Enter Idea Vault"
          TextButton(
            onPressed: () {
              HapticFeedback.lightImpact();
              Navigator.of(context).pop();
            },
            child: Text(
              'Enter Idea Vault',
              style: GoogleFonts.ubuntu(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF6B7280),
              ),
            ),
          ),

          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _buildOrbitingAvatar({
    required int index,
    required _OrbitPerson peer,
    required double angleProgress,
  }) {
    // 8 items distributed around ellipse (semi-major axis: 135, semi-minor axis: 95)
    final double baseAngle = (index / _shuffledPeers.length) * 2 * math.pi;
    final double currentAngle = baseAngle + (angleProgress * 2 * math.pi);

    const double a = 135.0; // horizontal radius
    const double b = 95.0;  // vertical radius

    final double x = a * math.cos(currentAngle);
    final double y = b * math.sin(currentAngle);

    // Scale slightly for 3D depth (closer at bottom, farther at top)
    final double depth = (math.sin(currentAngle) + 1.0) / 2.0; // 0.0 to 1.0
    final double scale = 0.85 + (depth * 0.25); // 0.85 to 1.10

    return Transform.translate(
      offset: Offset(x, y),
      child: Transform.scale(
        scale: scale,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: peer.avatarColor,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white, width: 2),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.15),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Center(
            child: Text(
              peer.avatarText,
              style: GoogleFonts.ubuntu(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ────────────────────────────────────────────────────────────────────────────
  // SCREEN 2: iOS-Style Frosted Notifications (From Reg Login design.jpg - Right)
  // ────────────────────────────────────────────────────────────────────────────
  Widget _buildScreen2Notifications(BuildContext context) {
    final now = DateTime.now();
    final timeString = DateFormat('h:mm').format(now);
    final dayDateString = DateFormat('EEEE, MMMM d').format(now);

    final peer1 = _shuffledPeers.isNotEmpty ? _shuffledPeers[0] : _orbitPeers[0];
    final peer2 = _shuffledPeers.length > 1 ? _shuffledPeers[1] : _orbitPeers[1];

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 20),
      decoration: BoxDecoration(
        // Sunset pastel gradient matching reference image exactly
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFFFFF0F5),
            Color(0xFFFEE8F0),
            Color(0xFFF5E3F5),
            Color(0xFFE8EEFB),
          ],
        ),
        borderRadius: BorderRadius.circular(32),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Column(
          children: [
            // Mock iOS Status Bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    timeString,
                    style: GoogleFonts.ubuntu(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                      color: const Color(0xFF111827),
                    ),
                  ),
                  Container(
                    width: 70,
                    height: 18,
                    decoration: BoxDecoration(
                      color: Colors.black,
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  Row(
                    children: [
                      const Icon(Icons.signal_cellular_4_bar_rounded, size: 13, color: Color(0xFF111827)),
                      const SizedBox(width: 4),
                      const Icon(Icons.wifi_rounded, size: 13, color: Color(0xFF111827)),
                      const SizedBox(width: 4),
                      Container(
                        width: 20,
                        height: 10,
                        decoration: BoxDecoration(
                          border: Border.all(color: const Color(0xFF111827), width: 1),
                          borderRadius: BorderRadius.circular(3),
                        ),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Container(
                            width: 14,
                            height: 7,
                            margin: const EdgeInsets.all(1),
                            decoration: BoxDecoration(
                              color: const Color(0xFF10B981),
                              borderRadius: BorderRadius.circular(1.5),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            // Live Lockscreen Large Clock, Date & Interactive Shuffle Button
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  dayDateString,
                  style: GoogleFonts.ubuntu(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF8B5CF6),
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: _shufflePeers,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.04),
                          blurRadius: 4,
                          offset: const Offset(0, 1),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.shuffle_rounded, size: 11, color: Color(0xFF7C3AED)),
                        const SizedBox(width: 3),
                        Text(
                          'Shuffle',
                          style: GoogleFonts.ubuntu(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFF7C3AED),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            Text(
              timeString,
              style: GoogleFonts.ubuntu(
                fontSize: 52,
                fontWeight: FontWeight.w900,
                color: Colors.white,
                letterSpacing: -1,
                shadows: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.08),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // ── iOS Frosted Notification Card 1 (Dynamic Shuffled Peer 1) ──
            _buildNotificationCard(
              avatarInitials: peer1.avatarText,
              avatarColor: peer1.avatarColor,
              badgeEmoji: peer1.badgeEmoji,
              badgeColor: peer1.badgeColor,
              name: peer1.name,
              time: peer1.time,
              message: peer1.notificationMessage,
            ),

            const SizedBox(height: 10),

            // ── iOS Frosted Notification Card 2 (Dynamic Shuffled Peer 2) ──
            _buildNotificationCard(
              avatarInitials: peer2.avatarText,
              avatarColor: peer2.avatarColor,
              badgeEmoji: peer2.badgeEmoji,
              badgeColor: peer2.badgeColor,
              name: peer2.name,
              time: peer2.time,
              message: peer2.notificationMessage,
            ),

            const SizedBox(height: 14),

            // Floating 3D Memoji / Avatar Bubble Heads
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _buildMemojiBubble('GO', const Color(0xFFBBF7D0), 32),
                const SizedBox(width: 14),
                _buildMemojiBubble('LAB', const Color(0xFFFBCFE8), 44),
                const SizedBox(width: 14),
                _buildMemojiBubble('IDEA', const Color(0xFFFED7AA), 36),
                const SizedBox(width: 14),
                _buildMemojiBubble('PRO', const Color(0xFFE9D5FF), 30),
              ],
            ),

            const Spacer(),

            // Title: "Stay in orbit with visionary pioneers."
            Text(
              'Stay in orbit with visionary pioneers.',
              style: GoogleFonts.ubuntu(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: const Color(0xFF111827),
                letterSpacing: -0.3,
              ),
              textAlign: TextAlign.center,
            ),

            const SizedBox(height: 4),

            // Subtitle
            Text(
              'Inspiration, research benchmarks, and peer citations delivered to your sovereign vault.',
              style: GoogleFonts.ubuntu(
                fontSize: 12.5,
                color: const Color(0xFF6B7280),
              ),
              textAlign: TextAlign.center,
            ),

            const SizedBox(height: 16),

            // Button 1: "Enter Idea Vault"(Black pill)
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  HapticFeedback.mediumImpact();
                  Navigator.of(context).pop();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF111827),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(30),
                  ),
                  elevation: 0,
                ),
                child: Text(
                  'Enter Idea Vault',
                  style: GoogleFonts.ubuntu(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
              ),
            ),

            const SizedBox(height: 8),

            // Button 2: "Another time" (Text button)
            TextButton(
              onPressed: () {
                HapticFeedback.lightImpact();
                Navigator.of(context).pop();
              },
              child: Text(
                'Another time',
                style: GoogleFonts.ubuntu(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF6B7280),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNotificationCard({
    required String avatarInitials,
    required Color avatarColor,
    required String badgeEmoji,
    required Color badgeColor,
    required String name,
    required String time,
    required String message,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          // Avatar with badge
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: avatarColor,
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Text(
                    avatarInitials,
                    style: GoogleFonts.ubuntu(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                ),
              ),
              Positioned(
                right: -2,
                bottom: -2,
                child: Container(
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    color: badgeColor,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 1.5),
                  ),
                  child: Center(
                    child: ProfessionalIcon(badgeEmoji, size: 9, color: Colors.white),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      name,
                      style: GoogleFonts.ubuntu(
                        fontWeight: FontWeight.bold,
                        fontSize: 13.5,
                        color: const Color(0xFF111827),
                      ),
                    ),
                    Text(
                      time,
                      style: GoogleFonts.ubuntu(
                        fontSize: 11,
                        color: const Color(0xFF9CA3AF),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  message,
                  style: GoogleFonts.ubuntu(
                    fontSize: 12,
                    color: const Color(0xFF4B5563),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMemojiBubble(String emoji, Color bg, double size) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bg,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Center(
        child: ProfessionalIcon(
          emoji,
          size: size * 0.52,
          color: const Color(0xFF1E293B),
        ),
      ),
    );
  }
}

/// Custom painter for the concentric orbit lines
class _OrbitRingPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);

    final paintOuter = Paint()
      ..color = const Color(0xFFE2E8F0)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    final paintInner = Paint()
      ..color = const Color(0xFFF1F5F9)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    // Draw outer ellipse
    canvas.drawOval(
      Rect.fromCenter(center: center, width: 270, height: 190),
      paintOuter,
    );

    // Draw inner ellipse
    canvas.drawOval(
      Rect.fromCenter(center: center, width: 170, height: 120),
      paintInner,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
