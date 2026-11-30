import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/streak_repository.dart';
import '../domain/streak_models.dart';

// ─── Provider ────────────────────────────────────────────────────────────────

final streakRepositoryProvider = Provider<StreakRepository>(
  (_) => StreakRepository(),
);

final streakProvider = AsyncNotifierProvider<StreakNotifier, StreakSnapshot>(
  StreakNotifier.new,
);

// ─── Notifier ─────────────────────────────────────────────────────────────────

/// Manages all streak state: recording activity, applying freezes,
/// consuming milestones, and computing derived values.
///
/// Call [recordActivity] from ANYWHERE the user does meaningful work:
///   - Adding an idea
///   - Completing a task
///   - Opening any feature screen
///   - Submitting a job application
///   - Creating/updating research notes
class StreakNotifier extends AsyncNotifier<StreakSnapshot> {
  StreakRepository get _repo => ref.read(streakRepositoryProvider);

  @override
  Future<StreakSnapshot> build() async {
    final snapshot = await _repo.readSnapshot();
    // On first build, auto-evaluate the streak for today
    // (handles cross-midnight cases where the app is just opened)
    return _evaluateOnOpen(snapshot);
  }

  // ── Core: Record an Activity ───────────────────────────────────────────────

  /// Call when the user does any meaningful action.
  /// Returns the [StreakMilestone] if a new milestone was just hit (for celebration),
  /// or null if no milestone.
  Future<StreakMilestone?> recordActivity() async {
    final current = await future;
    final today = _todayStr();

    // Already recorded today → no-op (idempotent)
    if (current.completedToday) return null;

    int newCurrent;
    int newRecovery = current.recoveryDays;
    int newBroken = current.brokenStreakDays;
    final last = current.lastActivityDate;

    if (last == null) {
      // First ever activity
      newCurrent = 1;
    } else {
      final lastDate = _parseDate(last);
      final daysSince = _daysBetween(lastDate, DateTime.now());

      if (daysSince == 1) {
        // Consecutive day
        if (newBroken > 0) {
          // User is in 3-day recovery mode to repair previous streak
          newRecovery++;
          if (newRecovery >= 3) {
            // Recovery complete: restores previous streak plus 3 days!
            newCurrent = newBroken + 3;
            newBroken = 0;
            newRecovery = 0;
          } else {
            newCurrent = newRecovery;
          }
        } else {
          newCurrent = current.currentDays + 1;
        }
      } else if (daysSince == 0) {
        newCurrent = current.currentDays;
      } else if (daysSince == 2 && current.freezeCount > 0 && !current.freezeUsedToday) {
        newCurrent = current.currentDays + 1;
        await _burnFreeze();
      } else {
        // Streak broken: preserve previous streak for 3-day recovery
        if (current.currentDays > 1) {
          newBroken = current.currentDays;
        }
        newRecovery = 1;
        newCurrent = 1;
      }
    }

    final newLongest = newCurrent > current.longestDays ? newCurrent : current.longestDays;
    final newTotal   = current.totalDaysActive + (current.completedToday ? 0 : 1);

    await _repo.setCurrentDays(newCurrent);
    await _repo.setLongestDays(newLongest);
    await _repo.setLastActivityDate(today);
    await _repo.setTotalDaysActive(newTotal);
    await _repo.setRecoveryDays(newRecovery);
    await _repo.setBrokenStreakDays(newBroken);
    await _repo.recordActiveDate(today);

    final updatedDates = List<String>.from(current.activeDates);
    if (!updatedDates.contains(today)) updatedDates.add(today);

    final newSnapshot = current.copyWith(
      currentDays:      newCurrent,
      longestDays:      newLongest,
      lastActivityDate: today,
      totalDaysActive:  newTotal,
      recoveryDays:     newRecovery,
      brokenStreakDays: newBroken,
      activeDates:      updatedDates,
    );

    state = AsyncValue.data(newSnapshot);

    // Check for milestone
    return _checkMilestone(newCurrent);
  }

  // ── Freeze Management ──────────────────────────────────────────────────────

  /// Manually use a streak freeze to protect today.
  /// Returns true if the freeze was successfully applied.
  Future<bool> applyFreeze() async {
    final current = await future;
    if (current.freezeCount <= 0) return false;
    if (current.freezeUsedToday) return false;
    if (current.completedToday)  return false; // no need — already logged

    await _repo.setFreezeUsedToday(true);

    state = AsyncValue.data(current.copyWith(freezeUsedToday: true));
    return true;
  }

  /// Refill freezes based on longest streak (called on milestone hit or manually).
  Future<void> refreshFreezeQuota() async {
    final current = await future;
    final earned = maxFreezesForLongest(current.longestDays);
    final newCount = earned.clamp(current.freezeCount, 3);
    if (newCount != current.freezeCount) {
      await _repo.setFreezeCount(newCount);
      state = AsyncValue.data(current.copyWith(freezeCount: newCount));
    }
  }

  // ── Milestone Consumption ─────────────────────────────────────────────────

  /// Called by the UI after showing the celebration dialog.
  Future<void> markMilestoneSeen(int days) async {
    await _repo.setMilestoneSeen(days);
  }

  // ── Private helpers ────────────────────────────────────────────────────────

  Future<StreakSnapshot> _evaluateOnOpen(StreakSnapshot snapshot) async {
    final today = _todayStr();
    if (snapshot.lastActivityDate == null || snapshot.currentDays == 0) {
      return snapshot;
    }

    final lastDate = _parseDate(snapshot.lastActivityDate!);
    final daysSince = _daysBetween(lastDate, DateTime.now());

    if (daysSince <= 1 || snapshot.completedToday) {
      // Still valid — reset freeze used today if new day
      if (snapshot.lastActivityDate != today && snapshot.freezeUsedToday) {
        await _repo.setFreezeUsedToday(false);
        return snapshot.copyWith(freezeUsedToday: false);
      }
      return snapshot;
    }

    if (daysSince == 2 && snapshot.freezeCount > 0 && !snapshot.freezeUsedToday) {
      // Missed one day, freeze will auto-apply on next recordActivity
      return snapshot;
    }

    // daysSince >= 2 with no freeze → streak is broken, enter 3-day recovery
    if (daysSince >= 2 && !(snapshot.freezeCount > 0 && daysSince == 2)) {
      final broken = snapshot.currentDays > 1 ? snapshot.currentDays : snapshot.brokenStreakDays;
      await _repo.setCurrentDays(0);
      await _repo.setFreezeUsedToday(false);
      await _repo.setBrokenStreakDays(broken);
      await _repo.setRecoveryDays(0);
      return snapshot.copyWith(
        currentDays: 0,
        freezeUsedToday: false,
        brokenStreakDays: broken,
        recoveryDays: 0,
      );
    }

    return snapshot;
  }

  Future<void> _burnFreeze() async {
    final current = state.value;
    if (current == null) return;
    final newCount = (current.freezeCount - 1).clamp(0, 3);
    await _repo.setFreezeCount(newCount);
    await _repo.setFreezeUsedToday(true);
    state = AsyncValue.data(current.copyWith(
      freezeCount: newCount,
      freezeUsedToday: true,
    ));
  }

  Future<StreakMilestone?> _checkMilestone(int days) async {
    final milestone = StreakMilestone.forDays(days);
    if (milestone == null) return null;
    final seen = await _repo.getMilestoneSeen(days);
    if (seen) return null;
    // Don't mark seen yet — UI calls markMilestoneSeen after showing dialog
    return milestone;
  }

  static String _todayStr() {
    final n = DateTime.now();
    return '${n.year.toString().padLeft(4, '0')}-'
        '${n.month.toString().padLeft(2, '0')}-'
        '${n.day.toString().padLeft(2, '0')}';
  }

  static DateTime _parseDate(String s) {
    final parts = s.split('-');
    return DateTime(int.parse(parts[0]), int.parse(parts[1]), int.parse(parts[2]));
  }

  static int _daysBetween(DateTime a, DateTime b) {
    final aDate = DateTime(a.year, a.month, a.day);
    final bDate = DateTime(b.year, b.month, b.day);
    return bDate.difference(aDate).inDays.abs();
  }
}
