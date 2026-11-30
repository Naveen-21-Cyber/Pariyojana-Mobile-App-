import 'dart:math' as math;
import 'package:shared_preferences/shared_preferences.dart';
import '../../streak/data/streak_repository.dart';

// ─── XP Service ───────────────────────────────────────────────────────────────
//
// XP formula:
//   ideas    × 5   (count passed in by caller from ideasStreamProvider)
//   streak   × 10
//   sprints  × 3   (tracked locally in SharedPrefs)
//   research × 7   (future — 0 for now)
//   jobs     × 4   (future — 0 for now)
//
// Level = floor(sqrt(totalXp / 100)) + 1

class XpService {
  static const _kSprintsKey = 'engagement_total_sprints';

  final StreakRepository _streakRepo;

  XpService({required StreakRepository streakRepo}) : _streakRepo = streakRepo;

  /// Compute current XP. [ideaCount] must be passed by the caller
  /// (read from ideasStreamProvider).
  Future<XpSnapshot> computeSnapshot(int ideaCount) async {
    final prefs = await SharedPreferences.getInstance();
    final streakSnap = await _streakRepo.readSnapshot();

    final streakDays  = streakSnap.currentDays;
    final sprintCount = prefs.getInt(_kSprintsKey) ?? 0;

    final totalXp = _computeXp(
      ideaCount: ideaCount,
      streakDays: streakDays,
      sprintCount: sprintCount,
    );

    final level = _xpLevel(totalXp);
    final nextLevelXp = _xpForLevel(level + 1);
    final currentLevelXp = _xpForLevel(level);
    final progressInLevel = (totalXp - currentLevelXp)
        .clamp(0, nextLevelXp - currentLevelXp);
    final progressFraction = nextLevelXp > currentLevelXp
        ? progressInLevel / (nextLevelXp - currentLevelXp)
        : 1.0;

    return XpSnapshot(
      totalXp: totalXp,
      level: level,
      progressFraction: progressFraction.toDouble(),
      ideaXp: ideaCount * 5,
      streakXp: streakDays * 10,
      sprintXp: sprintCount * 3,
      researchXp: 0,
      jobXp: 0,
    );
  }

  /// Increment sprint count by 1 (call when a sprint finishes).
  Future<void> recordSprint() async {
    final prefs = await SharedPreferences.getInstance();
    final current = prefs.getInt(_kSprintsKey) ?? 0;
    await prefs.setInt(_kSprintsKey, current + 1);
  }

  // ── Pure helpers (testable) ───────────────────────────────────────────────

  static int computeXp({
    required int ideaCount,
    required int streakDays,
    required int sprintCount,
    int researchCount = 0,
    int jobCount = 0,
  }) => _computeXp(
        ideaCount: ideaCount,
        streakDays: streakDays,
        sprintCount: sprintCount,
        researchCount: researchCount,
        jobCount: jobCount,
      );

  static int _computeXp({
    required int ideaCount,
    required int streakDays,
    required int sprintCount,
    int researchCount = 0,
    int jobCount = 0,
  }) =>
      ideaCount * 5 +
      streakDays * 10 +
      sprintCount * 3 +
      researchCount * 7 +
      jobCount * 4;

  static int xpForLevel(int level) => _xpForLevel(level);
  static int levelFromXp(int totalXp) => _xpLevel(totalXp);

  static int _xpForLevel(int level) {
    if (level <= 1) return 0;
    return (level - 1) * (level - 1) * 100;
  }

  static int _xpLevel(int totalXp) =>
      math.sqrt(totalXp / 100).floor() + 1;
}

// ─── Snapshot ─────────────────────────────────────────────────────────────────

class XpSnapshot {
  final int totalXp;
  final int level;
  final double progressFraction; // 0.0–1.0 within current level
  final int ideaXp;
  final int streakXp;
  final int sprintXp;
  final int researchXp;
  final int jobXp;

  const XpSnapshot({
    required this.totalXp,
    required this.level,
    required this.progressFraction,
    required this.ideaXp,
    required this.streakXp,
    required this.sprintXp,
    required this.researchXp,
    required this.jobXp,
  });
}

// ─── RPG Level Unlocks Catalogue ──────────────────────────────────────────────

class SpotlightRpgEntry {
  final String id;
  final String title;
  final String subtitle;
  final String category;
  final int requiredLevel;
  final String lockHint;

  const SpotlightRpgEntry({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.category,
    required this.requiredLevel,
    required this.lockHint,
  });

  bool isUnlocked(int level) => level >= requiredLevel;
}

final kRpgUnlocks = <SpotlightRpgEntry>[
  const SpotlightRpgEntry(
    id: 'deep_research',
    title: 'Deep Research Mode',
    subtitle: 'AI-assisted full-document research synthesis',
    category: 'Power',
    requiredLevel: 3,
    lockHint: 'Reach Level 3 to unlock Deep Research Mode',
  ),
  const SpotlightRpgEntry(
    id: 'job_intel',
    title: 'Job Intelligence',
    subtitle: 'Smart JD matching and application analytics',
    category: 'Power',
    requiredLevel: 5,
    lockHint: 'Reach Level 5 to unlock Job Intelligence',
  ),
  const SpotlightRpgEntry(
    id: 'vault_guardian',
    title: 'Vault Guardian',
    subtitle: 'Advanced forensics wipe & decoy vault mode',
    category: 'Security',
    requiredLevel: 7,
    lockHint: 'Reach Level 7 to unlock Vault Guardian',
  ),
  const SpotlightRpgEntry(
    id: 'legendary_blinky',
    title: '⭐ Legendary Blinky',
    subtitle: 'Your AI companion evolves to Legendary tier',
    category: 'Companion',
    requiredLevel: 10,
    lockHint: 'Reach Level 10 — Blinky awaits legendary form',
  ),
  const SpotlightRpgEntry(
    id: 'sovereign_dashboard',
    title: 'Sovereign Dashboard',
    subtitle: 'Full analytics command center for your empire',
    category: 'Analytics',
    requiredLevel: 15,
    lockHint: 'Reach Level 15 for the Sovereign Dashboard',
  ),
];
