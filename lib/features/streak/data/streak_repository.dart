import 'package:shared_preferences/shared_preferences.dart';

/// Persistent data layer for the streak system.
/// Uses SharedPreferences (not encrypted DB) because streak data is non-sensitive
/// and must survive app reinstalls via Google Play Backup.
///
/// Key schema (all under prefix 'streak_'):
///   streak_current_days          int  – current active streak length
///   streak_longest_days          int  – all-time longest streak
///   streak_last_activity_date    str  – ISO date "yyyy-MM-dd" of last counted activity
///   streak_freeze_count          int  – streak shields remaining (0–3)
///   streak_freeze_used_today     bool – whether a freeze was burned today
///   streak_total_days_active     int  – lifetime total active days
///   streak_milestone_seen_N      bool – user has seen celebration for N-day milestone
class StreakRepository {
  static const _prefix = 'streak_';
  static const _keyCurrentDays         = '${_prefix}current_days';
  static const _keyLongestDays         = '${_prefix}longest_days';
  static const _keyLastActivityDate    = '${_prefix}last_activity_date';
  static const _keyFreezeCount         = '${_prefix}freeze_count';
  static const _keyFreezeUsedToday     = '${_prefix}freeze_used_today';
  static const _keyTotalDaysActive     = '${_prefix}total_days_active';
  static const _keyRecoveryDays        = '${_prefix}recovery_days';
  static const _keyBrokenStreakDays    = '${_prefix}broken_streak_days';
  static const _keyActiveDates         = '${_prefix}active_dates';
  static const _keyFirstInstallDate    = '${_prefix}first_install_date';
  static const _milestonePrefix        = '${_prefix}milestone_seen_';

  static Future<SharedPreferences> _prefs() => SharedPreferences.getInstance();

  // ── Reads ──────────────────────────────────────────────────────────────────

  Future<int>    getCurrentDays()      async => (await _prefs()).getInt(_keyCurrentDays)      ?? 0;
  Future<int>    getLongestDays()      async => (await _prefs()).getInt(_keyLongestDays)      ?? 0;
  Future<String?> getLastActivityDate() async => (await _prefs()).getString(_keyLastActivityDate);
  Future<int>    getFreezeCount()      async => (await _prefs()).getInt(_keyFreezeCount)      ?? 0;
  Future<bool>   getFreezeUsedToday()  async => (await _prefs()).getBool(_keyFreezeUsedToday) ?? false;
  Future<int>    getTotalDaysActive()  async => (await _prefs()).getInt(_keyTotalDaysActive)  ?? 0;
  Future<int>    getRecoveryDays()     async => (await _prefs()).getInt(_keyRecoveryDays)     ?? 0;
  Future<int>    getBrokenStreakDays() async => (await _prefs()).getInt(_keyBrokenStreakDays) ?? 0;
  Future<List<String>> getActiveDates() async => (await _prefs()).getStringList(_keyActiveDates) ?? [];
  Future<String> getFirstInstallDate() async {
    final p = await _prefs();
    final d = p.getString(_keyFirstInstallDate);
    if (d == null) {
      final defaultDate = StreakSnapshot._todayStr();
      await p.setString(_keyFirstInstallDate, defaultDate);
      return defaultDate;
    }
    return d;
  }
  Future<bool>   getMilestoneSeen(int days) async =>
      (await _prefs()).getBool('$_milestonePrefix$days') ?? false;

  // ── Writes ─────────────────────────────────────────────────────────────────

  Future<void> setCurrentDays(int v)   async => (await _prefs()).setInt(_keyCurrentDays, v);
  Future<void> setLongestDays(int v)   async => (await _prefs()).setInt(_keyLongestDays, v);
  Future<void> setLastActivityDate(String v) async => (await _prefs()).setString(_keyLastActivityDate, v);
  Future<void> setFreezeCount(int v)   async => (await _prefs()).setInt(_keyFreezeCount, v.clamp(0, 3));
  Future<void> setFreezeUsedToday(bool v) async => (await _prefs()).setBool(_keyFreezeUsedToday, v);
  Future<void> setTotalDaysActive(int v) async => (await _prefs()).setInt(_keyTotalDaysActive, v);
  Future<void> setRecoveryDays(int v)  async => (await _prefs()).setInt(_keyRecoveryDays, v);
  Future<void> setBrokenStreakDays(int v) async => (await _prefs()).setInt(_keyBrokenStreakDays, v);
  Future<void> recordActiveDate(String yyyyMmDd) async {
    final p = await _prefs();
    final list = p.getStringList(_keyActiveDates) ?? [];
    if (!list.contains(yyyyMmDd)) {
      list.add(yyyyMmDd);
      await p.setStringList(_keyActiveDates, list);
    }
  }
  Future<void> setMilestoneSeen(int days) async =>
      (await _prefs()).setBool('$_milestonePrefix$days', true);

  // ── Full snapshot (used by provider init) ──────────────────────────────────

  Future<StreakSnapshot> readSnapshot() async {
    final p = await _prefs();
    final currentDays = p.getInt(_keyCurrentDays) ?? 0;
    final lastActivity = p.getString(_keyLastActivityDate);
    final activeDates = List<String>.from(p.getStringList(_keyActiveDates) ?? []);

    // Backfill activeDates if streak existed prior to per-day tracking
    if (lastActivity != null && currentDays > 0 && !activeDates.contains(lastActivity)) {
      final parsedLast = DateTime.tryParse(lastActivity);
      if (parsedLast != null) {
        for (int i = 0; i < currentDays; i++) {
          final d = parsedLast.subtract(Duration(days: i));
          final ds =
              '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
          if (!activeDates.contains(ds)) {
            activeDates.add(ds);
          }
        }
        activeDates.sort();
        await p.setStringList(_keyActiveDates, activeDates);
      }
    }

    var firstInstall = p.getString(_keyFirstInstallDate);
    if (firstInstall == null) {
      if (activeDates.isNotEmpty) {
        final sorted = List<String>.from(activeDates)..sort();
        firstInstall = sorted.first;
      } else {
        firstInstall = lastActivity ?? StreakSnapshot._todayStr();
      }
      await p.setString(_keyFirstInstallDate, firstInstall);
    }

    return StreakSnapshot(
      currentDays:      currentDays,
      longestDays:      p.getInt(_keyLongestDays)          ?? 0,
      lastActivityDate: lastActivity,
      freezeCount:      p.getInt(_keyFreezeCount)          ?? 0,
      freezeUsedToday:  p.getBool(_keyFreezeUsedToday)     ?? false,
      totalDaysActive:  p.getInt(_keyTotalDaysActive)      ?? 0,
      recoveryDays:     p.getInt(_keyRecoveryDays)         ?? 0,
      brokenStreakDays: p.getInt(_keyBrokenStreakDays)     ?? 0,
      activeDates:      activeDates,
      firstInstallDate: firstInstall,
    );
  }
}

/// Immutable snapshot of all streak data — used as the Riverpod state shape.
class StreakSnapshot {
  final int currentDays;
  final int longestDays;
  final String? lastActivityDate;
  final int freezeCount;
  final bool freezeUsedToday;
  final int totalDaysActive;
  final int recoveryDays;
  final int brokenStreakDays;
  final List<String> activeDates;
  final String firstInstallDate;

  const StreakSnapshot({
    required this.currentDays,
    required this.longestDays,
    required this.lastActivityDate,
    required this.freezeCount,
    required this.freezeUsedToday,
    required this.totalDaysActive,
    this.recoveryDays = 0,
    this.brokenStreakDays = 0,
    this.activeDates = const [],
    this.firstInstallDate = '2026-10-18',
  });

  StreakSnapshot copyWith({
    int? currentDays,
    int? longestDays,
    String? lastActivityDate,
    int? freezeCount,
    bool? freezeUsedToday,
    int? totalDaysActive,
    int? recoveryDays,
    int? brokenStreakDays,
    List<String>? activeDates,
    String? firstInstallDate,
  }) =>
      StreakSnapshot(
        currentDays:      currentDays      ?? this.currentDays,
        longestDays:      longestDays      ?? this.longestDays,
        lastActivityDate: lastActivityDate ?? this.lastActivityDate,
        freezeCount:      freezeCount      ?? this.freezeCount,
        freezeUsedToday:  freezeUsedToday  ?? this.freezeUsedToday,
        totalDaysActive:  totalDaysActive  ?? this.totalDaysActive,
        recoveryDays:     recoveryDays     ?? this.recoveryDays,
        brokenStreakDays: brokenStreakDays ?? this.brokenStreakDays,
        activeDates:      activeDates      ?? this.activeDates,
        firstInstallDate: firstInstallDate ?? this.firstInstallDate,
      );

  /// True if user is currently repairing a lost streak (requires 3 consecutive days)
  bool get isUnderRepair => brokenStreakDays > 0 && recoveryDays < 3;

  /// True if the streak is at risk — user hasn't logged an activity today
  /// and has no freeze available.
  bool get isAtRisk {
    final today = _todayStr();
    final safe = lastActivityDate == today || freezeCount > 0 || freezeUsedToday;
    return currentDays > 0 && !safe;
  }

  /// True if user has already logged an activity today.
  bool get completedToday => lastActivityDate == _todayStr();

  static String _todayStr() {
    final n = DateTime.now();
    return '${n.year.toString().padLeft(4, '0')}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
  }

  @override
  String toString() =>
      'StreakSnapshot(current=$currentDays, longest=$longestDays, '
      'lastActivity=$lastActivityDate, freezes=$freezeCount, '
      'freezeUsedToday=$freezeUsedToday, total=$totalDaysActive)';
}
