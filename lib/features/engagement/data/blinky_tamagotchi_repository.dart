// lib/features/engagement/data/blinky_tamagotchi_repository.dart
// PARIYOJANA — Blinky Tamagotchi Repository with Local Persistence

import 'dart:math';
import 'package:shared_preferences/shared_preferences.dart';
import '../domain/blinky_tamagotchi_models.dart';

class BlinkyTamagotchiRepository {
  static const _kLastFed = 'pref_blinky_last_fed';
  static const _kLastCheckedIn = 'pref_blinky_last_checked_in';
  static const _kHungerLevel = 'pref_blinky_hunger_level';
  static const _kAffinity = 'pref_blinky_affinity_points';
  static const _kStreak = 'pref_blinky_checkin_streak';
  static const _kTotalFeeds = 'pref_blinky_total_feeds';
  static const _kTotalPets = 'pref_blinky_total_pets';
  static const _kTodayFocus = 'pref_blinky_today_focus';
  static const _kTodayMood = 'pref_blinky_today_mood';

  final SharedPreferences _prefs;

  BlinkyTamagotchiRepository(this._prefs);

  /// Loads current persisted state with real-time hunger decay calculation.
  BlinkyTamagotchiState loadState() {
    final lastFedIso = _prefs.getString(_kLastFed);
    final lastFed = lastFedIso != null ? DateTime.tryParse(lastFedIso) : null;

    final lastCheckedInIso = _prefs.getString(_kLastCheckedIn);
    final lastCheckedIn = lastCheckedInIso != null ? DateTime.tryParse(lastCheckedInIso) : null;

    int rawHunger = _prefs.getInt(_kHungerLevel) ?? 100;
    if (lastFed != null) {
      final hoursElapsed = DateTime.now().difference(lastFed).inHours;
      if (hoursElapsed > 0) {
        // Decays by 4% per elapsed hour
        rawHunger = max(0, rawHunger - (hoursElapsed * 4));
      }
    }

    final affinity = _prefs.getInt(_kAffinity) ?? 20;
    final streak = _prefs.getInt(_kStreak) ?? 1;
    final totalFeeds = _prefs.getInt(_kTotalFeeds) ?? 0;
    final totalPets = _prefs.getInt(_kTotalPets) ?? 0;
    final todayFocus = _prefs.getString(_kTodayFocus);
    final todayMood = _prefs.getString(_kTodayMood);

    return BlinkyTamagotchiState(
      lastFedAt: lastFed ?? DateTime.now(),
      lastCheckedInDate: lastCheckedIn,
      hungerLevel: rawHunger,
      affinityPoints: affinity,
      checkInStreak: streak,
      totalFeeds: totalFeeds,
      totalPets: totalPets,
      todayFocusGoal: todayFocus,
      todayMood: todayMood,
    );
  }

  /// Feeds Blinky an idea or task nugget. Restores hunger and adds affinity.
  Future<BlinkyTamagotchiState> feed(BlinkyTamagotchiState current, {int boost = 35}) async {
    final now = DateTime.now();
    final newHunger = min(100, current.hungerLevel + boost);
    final newAffinity = current.affinityPoints + 15;
    final newFeeds = current.totalFeeds + 1;

    await _prefs.setString(_kLastFed, now.toIso8601String());
    await _prefs.setInt(_kHungerLevel, newHunger);
    await _prefs.setInt(_kAffinity, newAffinity);
    await _prefs.setInt(_kTotalFeeds, newFeeds);

    return current.copyWith(
      lastFedAt: now,
      hungerLevel: newHunger,
      affinityPoints: newAffinity,
      totalFeeds: newFeeds,
      isExcited: true,
    );
  }

  /// Pets Blinky on the head. Adds small affinity and updates total pets.
  Future<BlinkyTamagotchiState> pet(BlinkyTamagotchiState current) async {
    final newAffinity = current.affinityPoints + 5;
    final newPets = current.totalPets + 1;

    await _prefs.setInt(_kAffinity, newAffinity);
    await _prefs.setInt(_kTotalPets, newPets);

    return current.copyWith(
      affinityPoints: newAffinity,
      totalPets: newPets,
    );
  }

  /// Performs the daily check-in with energy rating and single primary mission.
  Future<BlinkyTamagotchiState> checkIn(
    BlinkyTamagotchiState current, {
    required String mood,
    required String focusGoal,
  }) async {
    final now = DateTime.now();
    int newStreak = current.checkInStreak;

    if (current.lastCheckedInDate != null) {
      final daysDiff = now.difference(current.lastCheckedInDate!).inDays;
      if (daysDiff == 1) {
        newStreak += 1;
      } else if (daysDiff > 1) {
        newStreak = 1; // streak reset if skipped
      }
    } else {
      newStreak = 1;
    }

    final newAffinity = current.affinityPoints + 40;
    const newHunger = 100;

    await _prefs.setString(_kLastCheckedIn, now.toIso8601String());
    await _prefs.setString(_kLastFed, now.toIso8601String());
    await _prefs.setInt(_kStreak, newStreak);
    await _prefs.setInt(_kAffinity, newAffinity);
    await _prefs.setInt(_kHungerLevel, newHunger);
    await _prefs.setString(_kTodayMood, mood);
    await _prefs.setString(_kTodayFocus, focusGoal);

    return current.copyWith(
      lastCheckedInDate: now,
      lastFedAt: now,
      checkInStreak: newStreak,
      affinityPoints: newAffinity,
      hungerLevel: newHunger,
      todayMood: mood,
      todayFocusGoal: focusGoal,
      isExcited: true,
    );
  }
}

