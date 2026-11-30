/// A single streak milestone celebration — either from the fixed enum table
/// or synthesized dynamically for streaks beyond 365 days.
///
/// This is the universal data holder used by both [StreakMilestone] (enum) and
/// [StreakMilestoneData.forDays] (infinite generator).
class StreakMilestoneData {
  final int days;
  final String emoji;
  final String title;
  final String message;

  const StreakMilestoneData(this.days, this.emoji, this.title, this.message);

  /// Generates milestone data for ANY day count — no upper bound.
  ///
  /// Fixed checkpoints (Days 1–365):
  ///   1, 3, 7, 14, 21, 30, 50, 100, 200, 365
  ///
  /// Infinite checkpoints (Days 366+):
  ///   Every 365 days = year anniversary
  ///   Every 100 days = century
  ///   Every 50 days  = half-century
  ///
  /// Returns null on days with no celebration.
  static StreakMilestoneData? forDays(int days) {
    // ── Fixed early milestones ─────────────────────────────────────────────
    switch (days) {
      case 1:
        return const StreakMilestoneData(1, '1D', 'First Spark',
            "You started. That's the hardest part.");
      case 3:
        return const StreakMilestoneData(3, '3D', '3-Day Streak',
            'Three days of consistency — you\'re building momentum.');
      case 7:
        return const StreakMilestoneData(7, 'FAST', 'One Week',
            'A full week of showing up. This is becoming a habit.');
      case 14:
        return const StreakMilestoneData(14, '14D', 'Two Weeks',
            'Two weeks strong. You\'re in the top 5%.');
      case 21:
        return const StreakMilestoneData(21, '21D', '21-Day Habit',
            '21 days. Science says habits form around now. You did it.');
      case 30:
        return const StreakMilestoneData(30, '30D', 'Month Warrior',
            'One month of daily consistency. Absolutely unstoppable.');
      case 50:
        return const StreakMilestoneData(50, 'GO', '50-Day Legend',
            "50 days. You've built something most people never will.");
      case 100:
        return const StreakMilestoneData(100, 'PRO', 'Century Club',
            "100 days. You're in a league of your own, warrior.");
      case 200:
        return const StreakMilestoneData(200, 'ML', '200-Day Visionary',
            '200 days of showing up. This is no longer a habit — it\'s identity.');
      case 365:
        return const StreakMilestoneData(365, 'STAR', 'Year Champion',
            'A full year of daily focus. Your future self is forever grateful.');
    }

    // ── Infinite milestones (365+) ─────────────────────────────────────────
    if (days > 365) {
      // Year anniversaries take priority
      if (days % 365 == 0) {
        final years = days ~/ 365;
        final emoji = _yearEmoji(years);
        return StreakMilestoneData(
          days,
          emoji,
          '$years-Year Legend',
          '$years ${years == 1 ? 'year' : 'years'} of daily consistency. '
              'You are genuinely extraordinary. The world needs your kind of discipline.',
        );
      }

      // Century milestones (100, 200, 300, 400, 500...)
      if (days % 100 == 0) {
        return StreakMilestoneData(
          days,
          '•',
          '$days-Day Warrior',
          '$days days. Every century of consistency is a monument to your character. Keep going.',
        );
      }

      // Half-century milestones (450, 550, 650...)
      if (days % 50 == 0) {
        return StreakMilestoneData(
          days,
          '⭐',
          '$days-Day Milestone',
          '$days days strong. Half a century more of daily focus — extraordinary.',
        );
      }
    }

    return null;
  }

  static String _yearEmoji(int years) {
    // Escalating emojis for each year
    const emojis = ['STAR', 'GLOBE', '•', '•', '•', '•', '•', 'FAST', '3D', '•'];
    return emojis[(years - 1) % emojis.length];
  }
}

// ── Compatibility alias ────────────────────────────────────────────────────────
// The provider and widgets already import StreakMilestone — keep it as a typedef
// so no import changes are needed across the codebase.
typedef StreakMilestone = StreakMilestoneData;

// ─── Freeze quota ─────────────────────────────────────────────────────────────

/// Determines how many "streak shields" (freezes) the user has earned
/// based on their longest streak. Matches Duolingo's earned-rewards model.
///
/// Earning rules (lifetime longest streak):
///   ≥ 7   days → 1 freeze
///   ≥ 14  days → 2 freezes
///   ≥ 30  days → 3 freezes (maximum)
int maxFreezesForLongest(int longestDays) {
  if (longestDays >= 30) return 3;
  if (longestDays >= 14) return 2;
  if (longestDays >= 7)  return 1;
  return 0;
}

// ─── UI helpers ───────────────────────────────────────────────────────────────

/// Returns a short motivational label for the streak count — no ceiling.
String streakLabel(int days) {
  if (days == 0)        return 'No streak yet';
  if (days == 1)        return '1 day streak';
  if (days < 7)         return '$days day streak';
  if (days < 30)        return '$days day streak';
  if (days < 100) return'$days day streak';
  if (days < 365) return'$days day streak';
  final years = days ~/ 365;
  final rem   = days % 365;
  if (rem == 0) return'$years year streak';
  return'$days day streak';
}
